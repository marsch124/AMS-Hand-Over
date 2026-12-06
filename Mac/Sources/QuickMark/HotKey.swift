import AppKit
import Carbon.HIToolbox
import QuickMarkCore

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
        for (i, a) in CaptureAction.allCases.enumerated() {
            let c = AppSettings.combo(a)
            var mods: UInt32 = 0
            if c.modifiers & KeyCombo.control != 0 { mods |= UInt32(controlKey) }
            if c.modifiers & KeyCombo.option != 0 { mods |= UInt32(optionKey) }
            if c.modifiers & KeyCombo.command != 0 { mods |= UInt32(cmdKey) }
            if c.modifiers & KeyCombo.shift != 0 { mods |= UInt32(shiftKey) }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(i + 1))
            if RegisterEventHotKey(UInt32(c.keyCode), mods, id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref { refs[a] = ref }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        for (_, r) in refs { UnregisterEventHotKey(r) }
        if let handler { RemoveEventHandler(handler) }
    }
}
