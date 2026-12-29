import Foundation
import IOKit
import IOKit.hid

/// Native IOKit HID++ 2.0 / 4.2 driver for Logitech / Blue Yeti X
/// (VID 0x046D, PID 0x0AAF Standard & 0x0AC6 WoW Edition).
final class YetiXDriver: MicrophoneDriver {
    private static let vendorID = 0x046D
    private static let productIDs: Set<Int> = [0x0AAF, 0x0AC6]
    private static let usagePage = 0xFF43
    private static let deviceIndex: UInt8 = 0xFF
    private static let softwareID: UInt8 = 0x0A

    let capabilities = MicrophoneCapabilities(
        modelDisplayName: "YETI-X",
        modelBadge: "MODEL 80",
        coreAudioNameMatch: "Yeti X",
        supportedPatterns: PickupPattern.displayOrder,
        supportsLEDControl: true,
        supportsHeadphoneOut: true
    )

    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private var inputBuffer = [UInt8](repeating: 0, count: 64)

    private var featureIndices: [UInt16: UInt8] = [:]
    private var ledZoneCount: Int = 12
    private var pendingResponse: [UInt8]?
    private var isWaitingForResponse = false
    private var hidRunLoop: CFRunLoop?

    var onConnectionChanged: ((Bool, String?) -> Void)?
    var onPatternChanged: ((PickupPattern) -> Void)?

    private(set) var isHardwareConnected: Bool = false
    private(set) var firmwareVersion: String = "—"

    func start() {
        let thread = Thread { [weak self] in
            guard let self else { return }
            self.hidRunLoop = CFRunLoopGetCurrent()
            self.setupManager()
            CFRunLoopRun()
        }
        thread.name = "YetiDeck.HIDRunLoop"
        thread.start()
    }

    func stop() {
        if let rl = hidRunLoop {
            CFRunLoopPerformBlock(rl, CFRunLoopMode.defaultMode.rawValue) { [weak self] in
                self?.closeDevice()
                if let mgr = self?.manager {
                    IOHIDManagerUnscheduleFromRunLoop(mgr, rl, CFRunLoopMode.defaultMode.rawValue)
                    IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
                }
                CFRunLoopStop(rl)
            }
            CFRunLoopWakeUp(rl)
        }
    }

    private func setupManager() {
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = mgr

        let matches: [[String: Any]] = Self.productIDs.map { pid in
            [
                kIOHIDVendorIDKey: Self.vendorID,
                kIOHIDProductIDKey: pid,
                kIOHIDPrimaryUsagePageKey: Self.usagePage
            ]
        }
        IOHIDManagerSetDeviceMatchingMultiple(mgr, matches as CFArray)

        let ctx = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { context, _, _, device in
            guard let context else { return }
            Unmanaged<YetiXDriver>.fromOpaque(context).takeUnretainedValue().handleDeviceConnected(device)
        }, ctx)

        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { context, _, _, device in
            guard let context else { return }
            Unmanaged<YetiXDriver>.fromOpaque(context).takeUnretainedValue().handleDeviceRemoved(device)
        }, ctx)

        if let rl = hidRunLoop {
            IOHIDManagerScheduleWithRunLoop(mgr, rl, CFRunLoopMode.defaultMode.rawValue)
        }
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    private func handleDeviceConnected(_ dev: IOHIDDevice) {
        guard device == nil else { return }
        guard IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return }

        self.device = dev
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(dev, &inputBuffer, inputBuffer.count, { context, _, _, _, _, report, length in
            guard let context, length > 0 else { return }
            let me = Unmanaged<YetiXDriver>.fromOpaque(context).takeUnretainedValue()
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            me.handleInputReport(bytes)
        }, ctx)

        if let rl = hidRunLoop {
            IOHIDDeviceScheduleWithRunLoop(dev, rl, CFRunLoopMode.defaultMode.rawValue)
        }

        enumerateFeatures()
        isHardwareConnected = true
        let fw = firmwareVersion
        DispatchQueue.main.async { [weak self] in
            self?.onConnectionChanged?(true, fw)
        }

        if let pattern = queryPatternSync() {
            DispatchQueue.main.async { [weak self] in
                self?.onPatternChanged?(pattern)
            }
        }
    }

    private func handleDeviceRemoved(_ dev: IOHIDDevice) {
        if device === dev {
            closeDevice()
            isHardwareConnected = false
            firmwareVersion = "—"
            DispatchQueue.main.async { [weak self] in
                self?.onConnectionChanged?(false, nil)
            }
        }
    }

    private func closeDevice() {
        if let dev = device {
            if let rl = hidRunLoop {
                IOHIDDeviceUnscheduleFromRunLoop(dev, rl, CFRunLoopMode.defaultMode.rawValue)
            }
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            device = nil
        }
        featureIndices.removeAll()
    }

    private func handleInputReport(_ bytes: [UInt8]) {
        if isWaitingForResponse, bytes.count >= 4 {
            let swId = bytes[3] & 0x0F
            let isError = bytes[2] == 0xFF
            if swId == Self.softwareID || isError {
                pendingResponse = bytes
                return
            }
        }

        // Unsolicited hardware event (physical pattern button pressed on Yeti X)
        if let patternIdx = featureIndices[0x8330], bytes.count >= 5, bytes[2] == patternIdx {
            let fn = (bytes[3] >> 4) & 0x0F
            if fn == 0 || fn == 1, let pattern = PickupPattern(rawValue: bytes[4]) {
                DispatchQueue.main.async { [weak self] in
                    self?.onPatternChanged?(pattern)
                }
            }
        }
    }

    private func sendLongSync(featureIndex: UInt8, function: UInt8, params: [UInt8] = [], timeoutMs: Int = 180) -> [UInt8]? {
        guard let dev = device else { return nil }
        var packet = [UInt8](repeating: 0, count: 20)
        packet[0] = 0x11
        packet[1] = Self.deviceIndex
        packet[2] = featureIndex
        packet[3] = ((function & 0x0F) << 4) | (Self.softwareID & 0x0F)
        for (i, b) in params.prefix(16).enumerated() {
            packet[4 + i] = b
        }

        pendingResponse = nil
        isWaitingForResponse = true
        defer { isWaitingForResponse = false }

        guard IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, CFIndex(0x11), packet, packet.count) == kIOReturnSuccess else {
            return nil
        }

        let deadline = Date().addingTimeInterval(Double(timeoutMs) / 1000.0)
        while Date() < deadline {
            CFRunLoopRunInMode(.defaultMode, 0.004, false)
            if let resp = pendingResponse {
                return resp
            }
        }
        return nil
    }

    private func enumerateFeatures() {
        featureIndices.removeAll()
        guard let fsResp = sendLongSync(featureIndex: 0x00, function: 0x00, params: [0x00, 0x01]),
              fsResp.count >= 5, fsResp[2] != 0xFF else { return }
        let fsIdx = fsResp[4]
        featureIndices[0x0001] = fsIdx

        guard let countResp = sendLongSync(featureIndex: fsIdx, function: 0x00),
              countResp.count >= 5, countResp[2] != 0xFF else { return }
        let count = Int(countResp[4])

        for i in 1...max(1, count) {
            if let r = sendLongSync(featureIndex: fsIdx, function: 0x01, params: [UInt8(i)]),
               r.count >= 6, r[2] != 0xFF {
                let fid = (UInt16(r[4]) << 8) | UInt16(r[5])
                featureIndices[fid] = UInt8(i)
            }
        }

        // Read firmware version (0x0003)
        if let fwIdx = featureIndices[0x0003],
           let r = sendLongSync(featureIndex: fwIdx, function: 0x01, params: [0x00]),
           r.count >= 10, r[2] != 0xFF {
            let major = String(format: "%X", r[8])
            let minor = String(format: "%02X", r[9])
            firmwareVersion = "\(major).\(minor)"
        }

        // Read LED zone count (0x8070)
        if let ledIdx = featureIndices[0x8070],
           let r = sendLongSync(featureIndex: ledIdx, function: 0x00),
           r.count >= 5, r[2] != 0xFF {
            ledZoneCount = max(1, Int(r[4]))
        }
    }

    private func queryPatternSync() -> PickupPattern? {
        guard let idx = featureIndices[0x8330],
              let r = sendLongSync(featureIndex: idx, function: 0x01),
              r.count >= 5, r[2] != 0xFF else { return nil }
        return PickupPattern(rawValue: r[4])
    }

    func setPattern(_ pattern: PickupPattern) {
        guard let rl = hidRunLoop else { return }
        CFRunLoopPerformBlock(rl, CFRunLoopMode.defaultMode.rawValue) { [weak self] in
            guard let self, let idx = self.featureIndices[0x8330] else { return }
            _ = self.sendLongSync(featureIndex: idx, function: 0x02, params: [pattern.rawValue])
        }
        CFRunLoopWakeUp(rl)
    }

    func setLEDColor(r: UInt8, g: UInt8, b: UInt8) {
        guard let rl = hidRunLoop else { return }
        CFRunLoopPerformBlock(rl, CFRunLoopMode.defaultMode.rawValue) { [weak self] in
            guard let self, let idx = self.featureIndices[0x8070] else { return }
            let isOff = (r == 0 && g == 0 && b == 0)
            let effectID: UInt8 = isOff ? 0x00 : 0x01
            for zone in 0..<min(self.ledZoneCount, 12) {
                let params: [UInt8] = [
                    UInt8(zone), effectID, r, g, b,
                    0, 0, 0, 0, 0, 0, 0, 0x00
                ]
                _ = self.sendLongSync(featureIndex: idx, function: 0x03, params: params, timeoutMs: 80)
            }
        }
        CFRunLoopWakeUp(rl)
    }
}
