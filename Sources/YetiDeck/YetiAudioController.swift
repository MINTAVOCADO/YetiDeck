import Foundation
import CoreAudio
import AudioToolbox
import AVFoundation
import Accelerate

struct AudioMeterFrame {
    let left: Float
    let right: Float
    let peakLeft: Bool
    let peakRight: Bool
    let bands: [Float]      // 16 frequency bands (0.0 ... 1.0)
    let bandPeaks: [Float]  // 16 falling peak-hold markers (0.0 ... 1.0)
    let voiceActive: Bool
}

/// CoreAudio hardware controller + ultra-light real-time VU meter & 16-band vDSP spectrum analyzer.
final class YetiAudioController {
    private(set) var inputDeviceID: AudioDeviceID = kAudioObjectUnknown
    private(set) var outputDeviceID: AudioDeviceID = kAudioObjectUnknown
    private(set) var activeDeviceName: String = "Yeti X"

    var targetDeviceNameMatch: String? = "Yeti X"
    var onStateChanged: (() -> Void)?
    var onMeterUpdate: ((AudioMeterFrame) -> Void)?

    private var audioEngine: AVAudioEngine?
    private var isMetering = false

    // Ballistic smoothing state
    private var smoothL: Float = 0
    private var smoothR: Float = 0
    private var peakHoldL: Date = .distantPast
    private var peakHoldR: Date = .distantPast

    // 16-band VFD spectrum analyzer state (Accelerate vDSP)
    private let fftSize = 512
    private let log2n: vDSP_Length = 9 // 2^9 = 512
    private var fftSetup: FFTSetup?
    private var hannWindow: [Float] = []
    private var smoothBands = [Float](repeating: 0, count: 16)
    private var peakBands = [Float](repeating: 0, count: 16)

    private let listenerQueue = DispatchQueue(label: "com.yetideck.coreaudio", qos: .userInteractive)
    private var installedListeners: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []

    init() {
        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))
        hannWindow = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&hannWindow, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
    }

    deinit {
        if let setup = fftSetup {
            vDSP_destroy_fftsetup(setup)
        }
    }

    func start() {
        discoverDevices()
        installDeviceListListener()
    }

    func stop() {
        stopMetering()
        removeAllListeners()
    }

    func discoverDevices() {
        removeDeviceListeners()
        inputDeviceID = kAudioObjectUnknown
        outputDeviceID = kAudioObjectUnknown

        var propSize: UInt32 = 0
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &propSize) == noErr else { return }
        let count = Int(propSize) / MemoryLayout<AudioDeviceID>.size
        var devices = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &propSize, &devices) == noErr else { return }

        if let match = targetDeviceNameMatch {
            for dev in devices {
                let name = deviceName(dev)
                guard name.localizedCaseInsensitiveContains(match) else { continue }
                activeDeviceName = name
                if hasStreams(dev, scope: kAudioDevicePropertyScopeInput) { inputDeviceID = dev }
                if hasStreams(dev, scope: kAudioDevicePropertyScopeOutput) { outputDeviceID = dev }
            }
        }

        // Generic fallback: if preferred USB mic isn't plugged in, check system default input
        if inputDeviceID == kAudioObjectUnknown {
            var defID = AudioDeviceID(0)
            var sz = UInt32(MemoryLayout<AudioDeviceID>.size)
            var defAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDefaultInputDevice,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defAddr, 0, nil, &sz, &defID) == noErr,
               defID != kAudioObjectUnknown {
                let name = deviceName(defID)
                if !name.localizedCaseInsensitiveContains("MacBook") && !name.localizedCaseInsensitiveContains("Built-in") {
                    inputDeviceID = defID
                    activeDeviceName = name
                }
            }
        }

        if inputDeviceID != kAudioObjectUnknown {
            installControlListeners(device: inputDeviceID, scope: kAudioDevicePropertyScopeInput)
        }
        if outputDeviceID != kAudioObjectUnknown {
            installControlListeners(device: outputDeviceID, scope: kAudioDevicePropertyScopeOutput)
        }

        DispatchQueue.main.async { [weak self] in
            self?.onStateChanged?()
        }
    }

    // MARK: - Hardware Controls

    var micGain: Float {
        get { getVolume(device: inputDeviceID, scope: kAudioDevicePropertyScopeInput) ?? 0.65 }
        set { setVolume(device: inputDeviceID, scope: kAudioDevicePropertyScopeInput, value: max(0, min(1, newValue))) }
    }

    var micMuted: Bool {
        get { getMute(device: inputDeviceID, scope: kAudioDevicePropertyScopeInput) ?? false }
        set { setMute(device: inputDeviceID, scope: kAudioDevicePropertyScopeInput, muted: newValue) }
    }

    var phonesVolume: Float {
        get { getVolume(device: outputDeviceID, scope: kAudioDevicePropertyScopeOutput) ?? 0.55 }
        set { setVolume(device: outputDeviceID, scope: kAudioDevicePropertyScopeOutput, value: max(0, min(1, newValue))) }
    }

    var phonesMuted: Bool {
        get { getMute(device: outputDeviceID, scope: kAudioDevicePropertyScopeOutput) ?? false }
        set { setMute(device: outputDeviceID, scope: kAudioDevicePropertyScopeOutput, muted: newValue) }
    }

    var inputSampleRate: Double {
        get { getSampleRate(device: inputDeviceID) ?? 48000 }
        set {
            setSampleRate(device: inputDeviceID, rate: newValue)
            if outputDeviceID != kAudioObjectUnknown {
                setSampleRate(device: outputDeviceID, rate: newValue)
            }
        }
    }

    var isDefaultInput: Bool {
        guard inputDeviceID != kAudioObjectUnknown else { return false }
        var defID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &defID)
        return defID == inputDeviceID
    }

    func setAsDefaultInput() {
        guard inputDeviceID != kAudioObjectUnknown else { return }
        var dev = inputDeviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, size, &dev)
        DispatchQueue.main.async { [weak self] in self?.onStateChanged?() }
    }

    // MARK: - Real-Time VU Meter + 16-Band Spectrum Tap

    func startMetering() {
        guard !isMetering, inputDeviceID != kAudioObjectUnknown else { return }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .denied, .restricted:
            return
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                if granted {
                    DispatchQueue.main.async { self?.startMetering() }
                }
            }
            return
        case .authorized:
            break
        @unknown default:
            break
        }

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode

        if let audioUnit = inputNode.audioUnit {
            var devID = inputDeviceID
            AudioUnitSetProperty(
                audioUnit,
                kAudioOutputUnitProperty_CurrentDevice,
                kAudioUnitScope_Global,
                0,
                &devID,
                UInt32(MemoryLayout<AudioDeviceID>.size)
            )
        }

        let format = inputNode.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else { return }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.processAudioBuffer(buffer)
        }

        do {
            try engine.start()
            self.audioEngine = engine
            self.isMetering = true
        } catch {
            engine.inputNode.removeTap(onBus: 0)
        }
    }

    func stopMetering() {
        guard isMetering else { return }
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        isMetering = false
        smoothL = 0
        smoothR = 0
        smoothBands = [Float](repeating: 0, count: 16)
        peakBands = [Float](repeating: 0, count: 16)
        let empty = AudioMeterFrame(
            left: 0, right: 0, peakLeft: false, peakRight: false,
            bands: smoothBands, bandPeaks: peakBands, voiceActive: false
        )
        DispatchQueue.main.async { [weak self] in
            self?.onMeterUpdate?(empty)
        }
    }

    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else { return }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return }
        let chCount = Int(buffer.format.channelCount)

        func rmsAndPeak(_ ptr: UnsafePointer<Float>) -> (Float, Float) {
            var sumSq: Float = 0
            var peak: Float = 0
            for i in 0..<frameCount {
                let s = abs(ptr[i])
                sumSq += s * s
                if s > peak { peak = s }
            }
            return (sqrt(sumSq / Float(frameCount)), peak)
        }

        let (rmsL, peakL) = rmsAndPeak(channelData[0])
        let (rmsR, peakR) = chCount > 1 ? rmsAndPeak(channelData[1]) : (rmsL, peakL)

        func toVU(_ rms: Float) -> Float {
            guard rms > 0.0001 else { return 0 }
            let db = 20.0 * log10(rms)
            return max(0, min(1, (db + 42.0) / 45.0))
        }

        let targetL = toVU(rmsL)
        let targetR = toVU(rmsR)

        smoothL = targetL > smoothL ? (smoothL * 0.32 + targetL * 0.68) : (smoothL * 0.78 + targetL * 0.22)
        smoothR = targetR > smoothR ? (smoothR * 0.32 + targetR * 0.68) : (smoothR * 0.78 + targetR * 0.22)

        let now = Date()
        if peakL > 0.90 { peakHoldL = now.addingTimeInterval(0.65) }
        if peakR > 0.90 { peakHoldR = now.addingTimeInterval(0.65) }

        // Compute 16-band logarithmic voice spectrum via Accelerate vDSP
        computeSpectrum(channelData[0], count: min(frameCount, fftSize))

        let frame = AudioMeterFrame(
            left: smoothL,
            right: smoothR,
            peakLeft: now < peakHoldL,
            peakRight: now < peakHoldR,
            bands: smoothBands,
            bandPeaks: peakBands,
            voiceActive: max(smoothL, smoothR) > 0.14
        )

        DispatchQueue.main.async { [weak self] in
            self?.onMeterUpdate?(frame)
        }
    }

    private func computeSpectrum(_ samples: UnsafePointer<Float>, count: Int) {
        guard let setup = fftSetup, count >= fftSize else { return }

        var windowed = [Float](repeating: 0, count: fftSize)
        vDSP_vmul(samples, 1, hannWindow, 1, &windowed, 1, vDSP_Length(fftSize))

        let half = fftSize / 2
        var real = [Float](repeating: 0, count: half)
        var imag = [Float](repeating: 0, count: half)

        real.withUnsafeMutableBufferPointer { rBuf in
            imag.withUnsafeMutableBufferPointer { iBuf in
                var split = DSPSplitComplex(realp: rBuf.baseAddress!, imagp: iBuf.baseAddress!)
                windowed.withUnsafeBytes { rawPtr in
                    let complexPtr = rawPtr.bindMemory(to: DSPComplex.self)
                    vDSP_ctoz(complexPtr.baseAddress!, 2, &split, 1, vDSP_Length(half))
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))

                var mags = [Float](repeating: 0, count: half)
                vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(half))

                // 16 logarithmically-spaced voice frequency bands (~80 Hz to ~12 kHz)
                let edges = [1, 2, 3, 4, 6, 8, 11, 15, 20, 27, 36, 48, 64, 86, 116, 156, 210]
                for b in 0..<16 {
                    let lo = edges[b]
                    let hi = min(half - 1, max(lo + 1, edges[b + 1]))
                    var sum: Float = 0
                    for k in lo..<hi { sum += mags[k] }
                    let avg = sqrt(sum / Float(max(1, hi - lo))) / Float(fftSize) * 4.5
                    let db = avg > 0.00001 ? 20.0 * log10(avg) : -60.0
                    let norm = max(0, min(1, (db + 52.0) / 46.0))

                    // Fast attack, graceful VFD decay
                    if norm > smoothBands[b] {
                        smoothBands[b] = smoothBands[b] * 0.25 + norm * 0.75
                    } else {
                        smoothBands[b] = smoothBands[b] * 0.76 + norm * 0.24
                    }

                    // Peak-hold cap falls slowly
                    if smoothBands[b] >= peakBands[b] {
                        peakBands[b] = smoothBands[b]
                    } else {
                        peakBands[b] = max(0, peakBands[b] - 0.018)
                    }
                }
            }
        }
    }

    // MARK: - CoreAudio Low-Level Helpers

    private func deviceName(_ dev: AudioDeviceID) -> String {
        var nameRef: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceNameCFString,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &nameRef) == noErr,
              let cfStr = nameRef?.takeRetainedValue() else { return "" }
        return cfStr as String
    }

    private func hasStreams(_ dev: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var size: UInt32 = 0
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyDataSize(dev, &addr, 0, nil, &size)
        return size > 0
    }

    private func getVolume(device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Float? {
        guard device != kAudioObjectUnknown else { return nil }
        for elem: UInt32 in [0, 1] {
            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: scope, mElement: elem)
            if AudioObjectHasProperty(device, &addr) {
                var val: Float32 = 0
                var size = UInt32(MemoryLayout<Float32>.size)
                if AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &val) == noErr { return val }
            }
        }
        return nil
    }

    private func setVolume(device: AudioDeviceID, scope: AudioObjectPropertyScope, value: Float) {
        guard device != kAudioObjectUnknown else { return }
        var val = Float32(value)
        let size = UInt32(MemoryLayout<Float32>.size)
        var masterAddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: scope, mElement: 0)
        if AudioObjectHasProperty(device, &masterAddr) {
            AudioObjectSetPropertyData(device, &masterAddr, 0, nil, size, &val)
        } else {
            for elem: UInt32 in [1, 2] {
                var chAddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: scope, mElement: elem)
                if AudioObjectHasProperty(device, &chAddr) {
                    AudioObjectSetPropertyData(device, &chAddr, 0, nil, size, &val)
                }
            }
        }
    }

    private func getMute(device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool? {
        guard device != kAudioObjectUnknown else { return nil }
        for elem: UInt32 in [0, 1] {
            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: scope, mElement: elem)
            if AudioObjectHasProperty(device, &addr) {
                var val: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                if AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &val) == noErr { return val != 0 }
            }
        }
        return nil
    }

    private func setMute(device: AudioDeviceID, scope: AudioObjectPropertyScope, muted: Bool) {
        guard device != kAudioObjectUnknown else { return }
        var val: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: scope, mElement: 0)
        if AudioObjectHasProperty(device, &addr) {
            AudioObjectSetPropertyData(device, &addr, 0, nil, size, &val)
        }
    }

    private func getSampleRate(device: AudioDeviceID) -> Double? {
        guard device != kAudioObjectUnknown else { return nil }
        var sr: Float64 = 0
        var size = UInt32(MemoryLayout<Float64>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &sr) == noErr else { return nil }
        return sr
    }

    private func setSampleRate(device: AudioDeviceID, rate: Double) {
        guard device != kAudioObjectUnknown else { return }
        var sr = Float64(rate)
        let size = UInt32(MemoryLayout<Float64>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(device, &addr, 0, nil, size, &sr)
    }

    // MARK: - Property Listeners

    private func installDeviceListListener() {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.discoverDevices()
        }
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, listenerQueue, block)
        installedListeners.append((AudioObjectID(kAudioObjectSystemObject), addr, block))
    }

    private func installControlListeners(device: AudioDeviceID, scope: AudioObjectPropertyScope) {
        let selectors: [AudioObjectPropertySelector] = [
            kAudioDevicePropertyVolumeScalar,
            kAudioDevicePropertyMute,
            kAudioDevicePropertyNominalSampleRate
        ]
        for sel in selectors {
            var addr = AudioObjectPropertyAddress(mSelector: sel, mScope: scope, mElement: kAudioObjectPropertyElementMain)
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                DispatchQueue.main.async { self?.onStateChanged?() }
            }
            AudioObjectAddPropertyListenerBlock(device, &addr, listenerQueue, block)
            installedListeners.append((device, addr, block))
        }
    }

    private func removeDeviceListeners() {
        installedListeners.removeAll { (objID, addr, block) in
            if objID == AudioObjectID(kAudioObjectSystemObject) { return false }
            var mutableAddr = addr
            AudioObjectRemovePropertyListenerBlock(objID, &mutableAddr, listenerQueue, block)
            return true
        }
    }

    private func removeAllListeners() {
        for (objID, addr, block) in installedListeners {
            var mutableAddr = addr
            AudioObjectRemovePropertyListenerBlock(objID, &mutableAddr, listenerQueue, block)
        }
        installedListeners.removeAll()
    }
}
