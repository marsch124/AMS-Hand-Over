import SwiftUI
import AppKit

/// What a symbol of the bar says while the pointer rests on it: its name, its key, one plain line.
struct TipText: Equatable {
    var title: String
    var key: String?
    var line: String?
}

/// Shows one small explaining label under (or over) the bar, for the symbol the pointer is on.
/// Quicker and bigger than the Mac's own yellow tip: 0.35 s the first time, at once when moving along the bar.
final class TipCenter {
    static let shared = TipCenter()
    private var panel: NSPanel?
    private var pending: DispatchWorkItem?
    private var lastShown = Date.distantPast
    private weak var owner: NSView?
    private var monitor: Any?

    func enter(_ view: NSView, _ tip: TipText) {
        owner = view
        pending?.cancel()
        let quick = panel?.isVisible == true || Date().timeIntervalSince(lastShown) < 0.5
        let work = DispatchWorkItem { [weak self, weak view] in
            guard let self, let view, self.owner === view else { return }
            self.present(tip, over: view)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (quick ? 0.02 : 0.35), execute: work)
    }

    func leave(_ view: NSView) { if owner === view { hide() } }

    func hide() {
        pending?.cancel(); pending = nil; owner = nil
        if let p = panel, p.isVisible { lastShown = Date(); p.orderOut(nil) }
    }

    private func present(_ tip: TipText, over view: NSView) {
        guard let win = view.window, win.isVisible else { return }
        let rect = win.convertToScreen(view.convert(view.bounds, to: nil))
        let host = NSHostingView(rootView: TipView(tip: tip))
        let size = host.fittingSize
        host.setFrameSize(size)
        let p = panel ?? makePanel()
        panel = p
        p.contentView = host
        let vis = (win.screen ?? NSScreen.main)?.visibleFrame ?? win.frame
        var x = rect.midX - size.width / 2
        x = min(max(x, vis.minX + 4), vis.maxX - size.width - 4)
        var y = win.frame.minY - size.height - 4          // under the bar
        if y < vis.minY + 2 { y = win.frame.maxY + 4 }      // no room: over it
        y = min(max(y, vis.minY + 2), vis.maxY - size.height - 2)   // never off the screen's top or bottom
        p.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        p.invalidateShadow()   // the shadow follows this label's size, not the last one's
        p.orderFront(nil)
        // A click or a key puts the label away (a list may be opening right where it sits).
        if monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] e in
                self?.hide(); return e
            }
        }
    }

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 2)
        p.ignoresMouseEvents = true
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = true
        return p
    }
}

/// How wide a tip label is: as wide as its longest line, at most 380 pt.
enum TipWidth {
    static let maxWidth: CGFloat = 380
    static func width(_ tip: TipText) -> CGFloat {
        func w(_ s: String, _ f: NSFont) -> CGFloat { ceil((s as NSString).size(withAttributes: [.font: f]).width) + 4 }
        let caption = NSFont.preferredFont(forTextStyle: .caption1)
        let bold = NSFont.systemFont(ofSize: NSFont.preferredFont(forTextStyle: .callout).pointSize, weight: .semibold)
        var head = w(tip.title, bold)
        if let k = tip.key { head += 6 + w(k, caption) }
        let line = tip.line.map { w($0, caption) } ?? 0
        return min(maxWidth, max(head, line))
    }
}

private struct TipView: View {
    let tip: TipText
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(tip.title).font(.callout.weight(.semibold))
                if let k = tip.key { Text(k).font(.caption).foregroundStyle(.secondary) }
            }
            if let l = tip.line { Text(l).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        // A fixed width worked out from the words, so a long line wraps and the label grows
        // as tall as it needs (before: the height came from one line and long tips were cut).
        .frame(width: TipWidth.width(tip), alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        .padding(1)
    }
}

/// Lies over one symbol of the bar and only watches the pointer; clicks go straight through to the symbol.
final class HoverCatcher: NSView {
    var tip = TipText(title: "")
    var tipID: String? { didSet { if let tipID { Self.byID.setObject(self, forKey: tipID as NSString) } } }
    private var area: NSTrackingArea?
    static let byID = NSMapTable<NSString, HoverCatcher>.strongToWeakObjects()

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        // activeAlways: the bar is a panel that never becomes the key window.
        let a = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(a)
        area = a
    }
    override func mouseEntered(with event: NSEvent) { TipCenter.shared.enter(self, tip) }
    override func mouseExited(with event: NSEvent) { TipCenter.shared.leave(self) }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { TipCenter.shared.leave(self) }
    }
    /// Picture mode: shows the label of one symbol as if the pointer were on it.
    static func debugShow(_ id: String) {
        guard let v = byID.object(forKey: id as NSString) else { return }
        TipCenter.shared.enter(v, v.tip)
    }
}

struct HoverTip: NSViewRepresentable {
    let tip: TipText
    let id: String?
    func makeNSView(context: Context) -> HoverCatcher { let v = HoverCatcher(); v.tip = tip; v.tipID = id; return v }
    func updateNSView(_ v: HoverCatcher, context: Context) { v.tip = tip; v.tipID = id }
}

extension View {
    /// The explaining label of a bar symbol: name, key, one line.
    func hoverTip(_ title: String, key: String? = nil, _ line: String? = nil, id: String? = nil) -> some View {
        overlay(HoverTip(tip: TipText(title: title, key: key, line: line), id: id).allowsHitTesting(false))
    }
}
