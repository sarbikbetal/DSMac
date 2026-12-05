import Foundation
import IOKit.hid

public enum DS4HIDError: Error, LocalizedError {
    case failedToCreateManager
    case failedToOpenManager(IOReturn)

    public var errorDescription: String? {
        switch self {
        case .failedToCreateManager:
            return "Failed to initialize IOHIDManager."
        case .failedToOpenManager(let code):
            return "Failed to open IOHIDManager (IOReturn: \(code)). Ensure Input Monitoring permission is granted."
        }
    }
}

/// Manages DualShock 4 HID discovery and streaming input reports on the main CFRunLoop.
public final class DS4HIDManager: @unchecked Sendable {
    public var onConnect: ((DS4DeviceInfo) -> Void)?
    public var onDisconnect: ((DS4DeviceInfo) -> Void)?
    public var onState: ((DS4State) -> Void)?
    public var onLegacyBluetoothReport: (() -> Void)?

    private let seizeDevice: Bool
    private var manager: IOHIDManager?

    private final class DeviceContext {
        let device: IOHIDDevice
        let info: DS4DeviceInfo
        var calibration: DS4Calibration
        let reportBuffer: UnsafeMutablePointer<UInt8>
        let reportBufferLength: Int
        var warnedLegacyBT = false

        init(device: IOHIDDevice, info: DS4DeviceInfo, calibration: DS4Calibration) {
            self.device = device
            self.info = info
            self.calibration = calibration
            self.reportBufferLength = 512
            self.reportBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 512)
            self.reportBuffer.initialize(repeating: 0, count: 512)
        }

        deinit {
            reportBuffer.deallocate()
        }
    }

    private var activeContexts: [ObjectIdentifier: DeviceContext] = [:]

    public init(seizeDevice: Bool = false) {
        self.seizeDevice = seizeDevice
    }

    deinit {
        stop()
    }

    public func start() throws {
        guard manager == nil else { return }

        let hidManager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching = DS4DeviceIdentifier.matchingDictionaries() as CFArray
        IOHIDManagerSetDeviceMatchingMultiple(hidManager, matching)

        let context = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(
            hidManager,
            { ctx, _, _, device in
                guard let ctx else { return }
                let this = Unmanaged<DS4HIDManager>.fromOpaque(ctx).takeUnretainedValue()
                this.handleDeviceMatched(device)
            },
            context
        )

        IOHIDManagerRegisterDeviceRemovalCallback(
            hidManager,
            { ctx, _, _, device in
                guard let ctx else { return }
                let this = Unmanaged<DS4HIDManager>.fromOpaque(ctx).takeUnretainedValue()
                this.handleDeviceRemoved(device)
            },
            context
        )

        IOHIDManagerScheduleWithRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)

        let openOptions = seizeDevice
            ? IOOptionBits(kIOHIDOptionsTypeSeizeDevice)
            : IOOptionBits(kIOHIDOptionsTypeNone)
        let result = IOHIDManagerOpen(hidManager, openOptions)
        guard result == kIOReturnSuccess else {
            IOHIDManagerUnscheduleFromRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            throw DS4HIDError.failedToOpenManager(result)
        }

        self.manager = hidManager
    }

    public func stop() {
        guard let hidManager = manager else { return }
        for (_, ctx) in activeContexts {
            IOHIDDeviceRegisterInputReportCallback(
                ctx.device,
                ctx.reportBuffer,
                ctx.reportBufferLength,
                nil,
                nil
            )
            IOHIDDeviceClose(ctx.device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        activeContexts.removeAll()

        IOHIDManagerUnscheduleFromRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = nil
    }

    private func handleDeviceMatched(_ device: IOHIDDevice) {
        let key = ObjectIdentifier(device)
        guard activeContexts[key] == nil else { return }

        let openOptions = seizeDevice
            ? IOOptionBits(kIOHIDOptionsTypeSeizeDevice)
            : IOOptionBits(kIOHIDOptionsTypeNone)
        let openResult = IOHIDDeviceOpen(device, openOptions)
        if openResult != kIOReturnSuccess && seizeDevice {
            _ = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }

        let info = DS4DeviceIdentifier.deviceInfo(from: device)
        let calibration = DS4Calibration.read(from: device, transport: info.transport)
        let deviceCtx = DeviceContext(device: device, info: info, calibration: calibration)
        activeContexts[key] = deviceCtx

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(
            device,
            deviceCtx.reportBuffer,
            deviceCtx.reportBufferLength,
            { ctx, _, sender, _, _, reportPtr, reportLength in
                guard let ctx, let sender else { return }
                let this = Unmanaged<DS4HIDManager>.fromOpaque(ctx).takeUnretainedValue()
                let senderDevice = Unmanaged<IOHIDDevice>.fromOpaque(sender).takeUnretainedValue()
                this.handleInputReport(device: senderDevice, reportPtr: reportPtr, reportLength: reportLength)
            },
            selfPtr
        )

        onConnect?(info)
    }

    private func handleDeviceRemoved(_ device: IOHIDDevice) {
        let key = ObjectIdentifier(device)
        guard let deviceCtx = activeContexts.removeValue(forKey: key) else { return }
        IOHIDDeviceRegisterInputReportCallback(
            device,
            deviceCtx.reportBuffer,
            deviceCtx.reportBufferLength,
            nil,
            nil
        )
        onDisconnect?(deviceCtx.info)
    }

    private func handleInputReport(
        device: IOHIDDevice,
        reportPtr: UnsafeMutablePointer<UInt8>,
        reportLength: CFIndex
    ) {
        guard reportLength > 0 else { return }
        let key = ObjectIdentifier(device)
        guard let deviceCtx = activeContexts[key] else { return }

        let buffer = UnsafeBufferPointer(start: reportPtr, count: reportLength)

        // If Bluetooth is still sending 10-byte legacy 0x01 reports, retry feature report 0x05 once.
        if buffer[0] == 0x01 && buffer.count < 43 && deviceCtx.info.transport == .bluetooth {
            if !deviceCtx.warnedLegacyBT {
                deviceCtx.warnedLegacyBT = true
                deviceCtx.calibration = DS4Calibration.read(from: device, transport: .bluetooth)
                onLegacyBluetoothReport?()
            }
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        guard let state = DS4ReportParser.parse(
            report: buffer,
            calibration: deviceCtx.calibration,
            hostTimestampSeconds: now
        ) else {
            return
        }

        onState?(state)
    }
}
