import AppKit
import Carbon.HIToolbox
import QuickMarkCore

/// Which capture keys another app already holds (set each time the keys are registered).
enum HotKeyStatus {
    private(set) static var taken: Set<CaptureAction> = []
    static func set(_ t: Set<CaptureAction>) {
        guard t != taken else { return }
        taken = t
        NotificationCenter.default.post(name: .captureKeysTakenChanged, object: nil)
    }
}

extension Notification.Name {
    static let captureKeysTakenChanged = Notification.Name("AMSQuickMarkCaptureKeysTakenChanged")
}

/// The system-wide keys (they work in every app, without any special permission). One per action; registered again whenever Settings changes one.
final class HotKeyCenter {
    static let signature = OSType(0x414D_5351)   // "AMSQ"
    private var refs: [CaptureAction: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    private let action: (CaptureAction) -> Void
    private var observer: NSObjectProtocol?

    init(action: @escaping (CaptureAction) -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let ok = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                       nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard ok == noErr, id.signature == HotKeyCenter.signature,
                  CaptureAction.allCases.indices.contains(Int(id.id) - 1) else { return OSStatus(eventNotHandledErr) }
            let a = CaptureAction.allCases[Int(id.id) - 1]
            let hk = Unmanaged<HotKeyCenter>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { hk.action(a) }
            return noErr
        }, 1, &spec, me, &handler)
        registerAll()
        observer = NotificationCenter.default.addObserver(forName: .keysChanged, object: nil, queue: .main) { [weak self] _ in self?.registerAll() }
    }

    func registerAll() {
        for (_, r) in refs { UnregisterEventHotKey(r) }
        refs.removeAll()
        var taken: Set<CaptureAction> = []
        for (i, a) in CaptureAction.allCases.enumerated() {
            let c = AppSettings.combo(a)
            var mods: UInt32 = 0
            if c.modifiers & KeyCombo.control != 0 { mods |= UInt32(controlKey) }
            if c.modifiers & KeyCombo.option != 0 { mods |= UInt32(optionKey) }
            if c.modifiers & KeyCombo.command != 0 { mods |= UInt32(cmdKey) }
            if c.modifiers & KeyCombo.shift != 0 { mods |= UInt32(shiftKey) }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(i + 1))
            if RegisterEventHotKey(UInt32(c.keyCode), mods, id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref { refs[a] = ref } else { taken.insert(a) }
        }
        HotKeyStatus.set(taken)
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        for (_, r) in refs { UnregisterEventHotKey(r) }
        if let handler { RemoveEventHandler(handler) }
    }
}

/// Esc for the whole Mac while the screen is dimmed for a capture: it must always get you out, also when another app has the keyboard.
final class EscapeHotKey {
    static let signature = OSType(0x414D_5345)   // "AMSE"
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    /// False when the Mac refused the key; Esc then still works while the dimmed screen has the keyboard.
    private(set) var registered = false

    init(action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let ok = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                       nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard ok == noErr, id.signature == EscapeHotKey.signature else { return OSStatus(eventNotHandledErr) }
            let key = Unmanaged<EscapeHotKey>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { key.action() }   // keeps the key alive until its action has run
            return noErr
        }, 1, &spec, me, &handler)
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        registered = RegisterEventHotKey(UInt32(kVK_Escape), 0, id, GetApplicationEventTarget(), 0, &ref) == noErr && ref != nil
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
