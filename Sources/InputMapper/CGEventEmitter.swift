import CoreGraphics
import Foundation

public protocol InputEventSink: AnyObject {
    func moveMouse(dx: Double, dy: Double)
    func setMouseButton(_ button: MouseButton, down: Bool)
    func clickMouse(_ button: MouseButton)
    func scroll(_ event: ScrollEvent)
    func magnify(phase: MagnifyPhase, magnification: Double, mode: PinchZoomMode)
    func setKey(keyCode: UInt16, modifiers: [KeyModifier], down: Bool)
    func releaseAll()
}

public final class CGEventEmitter: InputEventSink {
    private let eventSource: CGEventSource?
    private var pressedMouseButtons: Set<MouseButton> = []
    private var pressedKeys: Set<UInt16> = []
    private var pinchKeyAccumulator: Double = 0
    private var virtualCursorPosition: CGPoint?
    private var lastMoveTimestamp: Double = 0

    public init() {
        self.eventSource = CGEventSource(stateID: .hidSystemState)
    }

    public func moveMouse(dx: Double, dy: Double) {
        guard dx != 0 || dy != 0 else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let systemLocation = currentCursorLocation()

        // Maintain high-precision floating-point cursor coordinates across packets to avoid
        // 1px stair-stepping; resync if an external physical mouse/trackpad moved the cursor.
        let basePosition: CGPoint
        if let tracked = virtualCursorPosition,
           now - lastMoveTimestamp < 0.25,
           hypot(tracked.x - systemLocation.x, tracked.y - systemLocation.y) < 24.0 {
            basePosition = tracked
        } else {
            basePosition = systemLocation
        }

        let next = clampToDisplays(CGPoint(x: basePosition.x + dx, y: basePosition.y + dy))
        virtualCursorPosition = next
        lastMoveTimestamp = now

        let eventType: CGEventType
        let cgButton: CGMouseButton
        if pressedMouseButtons.contains(.left) {
            eventType = .leftMouseDragged
            cgButton = .left
        } else if pressedMouseButtons.contains(.right) {
            eventType = .rightMouseDragged
            cgButton = .right
        } else if pressedMouseButtons.contains(.middle) {
            eventType = .otherMouseDragged
            cgButton = .center
        } else {
            eventType = .mouseMoved
            cgButton = .left
        }

        guard let event = CGEvent(
            mouseEventSource: eventSource,
            mouseType: eventType,
            mouseCursorPosition: next,
            mouseButton: cgButton
        ) else { return }

        event.setDoubleValueField(.mouseEventDeltaX, value: dx)
        event.setDoubleValueField(.mouseEventDeltaY, value: dy)
        event.post(tap: .cghidEventTap)
    }

    public func setMouseButton(_ button: MouseButton, down: Bool) {
        if down {
            pressedMouseButtons.insert(button)
        } else {
            pressedMouseButtons.remove(button)
        }

        let location = currentCursorLocation()
        let (eventType, cgButton) = cgMouseTypes(for: button, down: down)

        guard let event = CGEvent(
            mouseEventSource: eventSource,
            mouseType: eventType,
            mouseCursorPosition: location,
            mouseButton: cgButton
        ) else { return }

        event.post(tap: .cghidEventTap)
    }

    public func clickMouse(_ button: MouseButton) {
        setMouseButton(button, down: true)
        setMouseButton(button, down: false)
    }

    public func scroll(_ scrollEvent: ScrollEvent) {
        let intDX = Int32(scrollEvent.dx.rounded())
        let intDY = Int32(scrollEvent.dy.rounded())
        let isTerminalPhase = scrollEvent.phase == .ended || scrollEvent.phase == .cancelled || scrollEvent.momentumPhase == .end
        guard isTerminalPhase || intDX != 0 || intDY != 0 else { return }

        guard let event = CGEvent(
            scrollWheelEvent2Source: eventSource,
            units: .pixel,
            wheelCount: 2,
            wheel1: intDY,
            wheel2: intDX,
            wheel3: 0
        ) else { return }

        // Mark as native continuous trackpad scroll with phase & momentum metadata so macOS
        // supports 2D panning, horizontal swipe navigation, rubber-banding, and inertial coasting.
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64(intDY))
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: Int64(intDX))
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: scrollEvent.phase.rawValue)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: scrollEvent.momentumPhase.rawValue)

        event.post(tap: .cghidEventTap)
    }

    public func magnify(phase: MagnifyPhase, magnification: Double, mode: PinchZoomMode) {
        switch mode {
        case .off:
            return
        case .keys:
            if phase == .began || phase == .ended {
                pinchKeyAccumulator = 0
                return
            }
            pinchKeyAccumulator += magnification
            let step = 0.15
            while pinchKeyAccumulator >= step {
                pinchKeyAccumulator -= step
                // Cmd + '=' (Zoom In)
                setKey(keyCode: 24, modifiers: [.command], down: true)
                setKey(keyCode: 24, modifiers: [.command], down: false)
            }
            while pinchKeyAccumulator <= -step {
                pinchKeyAccumulator += step
                // Cmd + '-' (Zoom Out)
                setKey(keyCode: 27, modifiers: [.command], down: true)
                setKey(keyCode: 27, modifiers: [.command], down: false)
            }
        case .magnify:
            // Synthesize native macOS gesture magnify event (NSEventTypeGesture = 29,
            // kIOHIDEventTypeZoom = 8, field 110 = gesture type, 113 = magnification, 132 = phase).
            guard let event = CGEvent(source: eventSource) else { return }
            let gestureEventType = unsafeBitCast(UInt32(29), to: CGEventType.self)
            let gestureTypeField = unsafeBitCast(UInt32(110), to: CGEventField.self)
            let magnificationField = unsafeBitCast(UInt32(113), to: CGEventField.self)
            let gesturePhaseField = unsafeBitCast(UInt32(132), to: CGEventField.self)

            event.type = gestureEventType
            event.location = currentCursorLocation()
            event.setIntegerValueField(gestureTypeField, value: 8)
            event.setIntegerValueField(gesturePhaseField, value: phase.rawValue)
            event.setDoubleValueField(magnificationField, value: magnification)
            event.post(tap: .cghidEventTap)
        }
    }

    public func setKey(keyCode: UInt16, modifiers: [KeyModifier], down: Bool) {
        if down {
            pressedKeys.insert(keyCode)
        } else {
            pressedKeys.remove(keyCode)
        }

        guard let event = CGEvent(
            keyboardEventSource: eventSource,
            virtualKey: CGKeyCode(keyCode),
            keyDown: down
        ) else { return }

        event.flags = cgEventFlags(from: modifiers)
        event.post(tap: .cghidEventTap)
    }

    public func releaseAll() {
        let buttons = Array(pressedMouseButtons)
        for button in buttons {
            setMouseButton(button, down: false)
        }

        let keys = Array(pressedKeys)
        for keyCode in keys {
            setKey(keyCode: keyCode, modifiers: [], down: false)
        }
    }

    private func currentCursorLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    private func clampToDisplays(_ point: CGPoint) -> CGPoint {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return point
        }

        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetActiveDisplayList(displayCount, &displays, &displayCount) == .success else {
            return point
        }

        var nearestPoint = point
        var bestDistanceSquared = Double.greatestFiniteMagnitude

        for i in 0..<Int(displayCount) {
            let bounds = CGDisplayBounds(displays[i])
            if bounds.contains(point) {
                return point
            }
            let clampedX = min(max(point.x, bounds.minX), bounds.maxX - 1)
            let clampedY = min(max(point.y, bounds.minY), bounds.maxY - 1)
            let distSq = pow(point.x - clampedX, 2) + pow(point.y - clampedY, 2)
            if distSq < bestDistanceSquared {
                bestDistanceSquared = distSq
                nearestPoint = CGPoint(x: clampedX, y: clampedY)
            }
        }

        return nearestPoint
    }

    private func cgMouseTypes(for button: MouseButton, down: Bool) -> (CGEventType, CGMouseButton) {
        switch button {
        case .left:
            return (down ? .leftMouseDown : .leftMouseUp, .left)
        case .right:
            return (down ? .rightMouseDown : .rightMouseUp, .right)
        case .middle:
            return (down ? .otherMouseDown : .otherMouseUp, .center)
        }
    }

    private func cgEventFlags(from modifiers: [KeyModifier]) -> CGEventFlags {
        var flags: CGEventFlags = []
        for mod in modifiers {
            switch mod {
            case .command: flags.insert(.maskCommand)
            case .shift: flags.insert(.maskShift)
            case .option: flags.insert(.maskAlternate)
            case .control: flags.insert(.maskControl)
            case .function: flags.insert(.maskSecondaryFn)
            }
        }
        return flags
    }
}
