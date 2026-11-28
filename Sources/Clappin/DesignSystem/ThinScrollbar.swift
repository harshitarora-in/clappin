import SwiftUI
import AppKit

/// Gives the enclosing scroll view the thin, rounded macOS scrollbar, flush with the window's right edge,
/// even when a mouse is connected. Without this, a mouse gets the old wide gutter with a grey track.
private final class ScrollerProbe: NSView {
    private var flashed = false
    private var observer: NSObjectProtocol?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in self?.apply(flash: true) }
        // macOS can switch scrollbar style when a mouse is plugged in or the setting changes. Keep ours.
        observer = NotificationCenter.default.addObserver(
            forName: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.apply(flash: false) }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func apply(flash: Bool) {
        guard let scrollView = enclosingScrollView else { return }
        let changed = scrollView.scrollerStyle != .overlay
        scrollView.scrollerStyle = .overlay
        scrollView.scrollerKnobStyle = .dark
        scrollView.autohidesScrollers = true
        scrollView.hasHorizontalScroller = false
        if changed {
            // The old wide bar had reserved a strip on the right. Re-lay out so the content, and the bar, reach the edge.
            scrollView.tile()
            scrollView.needsLayout = true
            scrollView.layoutSubtreeIfNeeded()
        }
        if flash && !flashed {
            flashed = true
            scrollView.flashScrollers()   // shows the bar once so you know the page scrolls
        }
    }
}

private struct ScrollerStyler: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ScrollerProbe(frame: .zero) }
    func updateNSView(_ view: NSView, context: Context) { (view as? ScrollerProbe)?.apply(flash: false) }
}

extension View {
    /// Put this on the content of a ScrollView.
    func thinScrollbar() -> some View { background(ScrollerStyler()) }
}
