import AppKit
import SwiftUI

/// What the floating panel shows for one request.
final class ReviewModel: ObservableObject {
    enum State: Equatable {
        case loading
        case result(String)
        case error(String, offerSettings: Bool)
    }

    @Published var mode = RewriteMode.translate(Languages.language(code: "EN"), .auto)
    @Published var state = State.loading
    /// Screenshot translation shows the recognised text above the translation.
    @Published var original: String?
    /// Drives the appear animation.
    @Published var shown = false
    /// Whether there is a request to run again (not when the selection couldn't be read).
    @Published var canRetry = false
    /// The error's button: 打开设置, or 去授权 when it opens System Settings instead.
    @Published var settingsTitle = L.openSettings
    /// Translation cards stay open on clicks elsewhere while this is on; remembered.
    @Published var pinned = Preferences.pinTranslationCard
    /// The text just copied from a pinned card, whose button then says 已复制 for a moment.
    @Published var copied: String?
    var onReplace: (String) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onOpenSettings: () -> Void = {}
    var onRetry: () -> Void = {}
    var onChangeLanguage: (TranslateLanguage) -> Void = { _ in }
    var onChangeStyle: (TranslateStyle) -> Void = { _ in }

    /// Copies [text] from a translation to read: a pinned card stays and says so, any other closes.
    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        guard pinned else {
            onClose()
            return
        }
        copied = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            if self?.copied == text { self?.copied = nil }
        }
    }
}

/// A small panel near the pointer that takes Return / Esc without pulling focus from the app
/// whose text is being changed. Styled after macOS Writing Tools.
final class ReviewPanelController {
    private let model = ReviewModel()
    /// Called when a card goes away, whoever closed it: its request is then no longer wanted.
    var onClosed: () -> Void = {}
    /// Set while a fade-out runs; a show in the meantime cancels the pending orderOut.
    private var closing: UUID?
    /// Near the bottom of the screen the card opens above its anchor and grows upward.
    private var growsUp = false
    /// Watches clicks in other apps while a translation to read is shown.
    private var outsideClickMonitor: Any?
    private lazy var panel: KeyablePanel = {
        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 160),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: true
        )
        // The rounded card and its shadow are drawn by SwiftUI; the window itself stays invisible.
        // A window shadow would follow the window's rectangle, which shows around the round card
        // once the card fades in from transparent.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = FirstClickHostingView(rootView: ReviewView(model: model))
        return panel
    }()

    struct Actions {
        var replace: (String) -> Void
        var openSettings: () -> Void
        var retry: () -> Void
        var changeLanguage: (TranslateLanguage) -> Void
        var changeStyle: (TranslateStyle) -> Void = { _ in }
    }

    /// [anchor]: the selected text on screen, when the app reports it; otherwise the pointer is used.
    /// [takesKeys] false leaves the keyboard with the app being read, until `takeKeys()`.
    func show(mode: RewriteMode, actions: Actions, anchor: NSRect? = nil, takesKeys: Bool = true) {
        model.mode = mode
        model.state = .loading
        model.original = nil
        model.copied = nil
        model.canRetry = false
        model.onReplace = actions.replace
        model.onOpenSettings = actions.openSettings
        model.onRetry = actions.retry
        model.onChangeLanguage = actions.changeLanguage
        model.onChangeStyle = actions.changeStyle
        model.onClose = { [weak self] in self?.close() }
        closing = nil
        panel.alphaValue = 1
        model.shown = false
        place(anchor: anchor)
        panel.takesKeys = takesKeys
        if takesKeys { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }
        watchOutsideClicks(mode: mode)
        DispatchQueue.main.async { [model] in
            withAnimation(.spring(duration: 0.28, bounce: 0.18)) { model.shown = true }
        }
    }

    /// Return, Esc and ⌘C go to the card from here on.
    func takeKeys() {
        panel.takesKeys = true
        panel.makeKey()
    }

    /// Back to the spinner for another try, keeping the panel where the user put it.
    func showLoading(mode: RewriteMode) {
        model.mode = mode
        animateResize { $0.state = .loading }
    }

    /// [original]: the recognised text, for screenshot translation.
    func showResult(_ text: String, original: String? = nil) {
        model.canRetry = true
        animateResize {
            $0.original = original
            $0.state = .result(text)
        }
    }

    func showError(_ message: String, offerSettings: Bool = false, canRetry: Bool = false, settingsTitle: String = L.openSettings) {
        model.canRetry = canRetry
        model.settingsTitle = settingsTitle
        animateResize { $0.state = .error(message, offerSettings: offerSettings) }
    }

    /// Fades out; [animated] false hides at once, before focus goes back to the source app.
    func close(animated: Bool = true) {
        stopWatchingOutsideClicks()
        guard panel.isVisible else { return }
        if closing == nil { onClosed() }
        guard animated else {
            closing = nil
            panel.orderOut(nil)
            panel.alphaValue = 1
            return
        }
        let token = UUID()
        closing = token
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.14
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, self.closing == token else { return }
            self.closing = nil
            self.panel.orderOut(nil)
            self.panel.alphaValue = 1
        })
    }

    var isVisible: Bool { panel.isVisible && closing == nil }

    /// A translation to read with the pin on: clicks elsewhere leave it open. Errors aren't kept.
    var staysOpen: Bool {
        guard case .read = model.mode, model.pinned else { return false }
        if case .error = model.state { return false }
        return true
    }

    /// Translations to read have nothing to replace, so a click anywhere else dismisses them unless
    /// pinned. A global monitor only sees clicks that go to other apps, so clicks on the card, and on
    /// its language menu, never count; neither do clicks while the text is still being read.
    private func watchOutsideClicks(mode: RewriteMode) {
        stopWatchingOutsideClicks()
        guard case .read = mode else { return }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.isVisible, self.model.state != .loading, !self.staysOpen else { return }
                self.model.onClose()
            }
        }
    }

    private func stopWatchingOutsideClicks() {
        if let monitor = outsideClickMonitor { NSEvent.removeMonitor(monitor) }
        outsideClickMonitor = nil
    }

    /// Below the selection (or the pointer) and to its right, or above it when there isn't room
    /// below for a full result; kept on screen.
    private func place(anchor: NSRect?) {
        let mouse = NSEvent.mouseLocation
        let target = anchor ?? NSRect(x: mouse.x + 12, y: mouse.y - 16, width: 0, height: 24)
        let screen = NSScreen.screens.first { $0.frame.intersects(target.insetBy(dx: -1, dy: -1)) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let roomBelow = target.minY - 6 - visible.minY
        let roomAbove = visible.maxY - target.maxY - 6
        growsUp = roomBelow < Self.roomForResult && roomAbove > roomBelow
        resize()
        var frame = panel.frame
        // The card sits inside a transparent margin that holds its shadow.
        frame.origin.x = target.minX - Self.margin
        frame.origin.y = growsUp ? target.maxY + 6 - Self.margin : target.minY - 6 - frame.height + Self.margin
        panel.setFrame(clamped(frame, to: visible), display: true)
    }

    /// A typical result's height; with less room than this below, the card opens upward.
    private static let roomForResult: CGFloat = 320

    /// Moved (not resized) so the card itself, not its shadow margin, stays inside [visible].
    private func clamped(_ frame: NSRect, to visible: NSRect) -> NSRect {
        guard !visible.isEmpty else { return frame }
        var frame = frame
        frame.origin.x = min(max(frame.origin.x, visible.minX + 8 - Self.margin), visible.maxX - frame.width - 8 + Self.margin)
        frame.origin.y = min(max(frame.origin.y, visible.minY + 8 - Self.margin), visible.maxY - frame.height - 8 + Self.margin)
        return frame
    }

    private func animateResize(_ change: (ReviewModel) -> Void) {
        withAnimation(.easeOut(duration: 0.18)) { change(model) }
        resize(animate: true)
    }

    /// Grows or shrinks to the content, keeping the top edge where it was (the bottom edge when it
    /// opened upward), and moves back on screen if it would leave it.
    private func resize(animate: Bool = false) {
        guard let content = panel.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        var frame = panel.frame
        let top = frame.maxY
        frame.size = NSSize(width: Self.width + 2 * Self.margin, height: min(max(size.height, 96 + 2 * Self.margin), 560 + 2 * Self.margin))
        if !growsUp { frame.origin.y = top - frame.height }
        if panel.isVisible, let visible = (panel.screen ?? NSScreen.main)?.visibleFrame {
            frame = clamped(frame, to: visible)
        }
        panel.setFrame(frame, display: true, animate: animate && panel.isVisible)
    }

    static let width: CGFloat = 460
    /// Transparent space around the card, wide enough that its shadow fades out before the edge.
    static let margin: CGFloat = 40
}

/// Non-activating panels can't become key by default; this one must, to receive Return and Esc.
/// Not while the selection is still being read, though: the simulated ⌘C would copy from the card.
private final class KeyablePanel: NSPanel {
    var takesKeys = true
    override var canBecomeKey: Bool { takesKeys }
}

private struct ReviewView: View {
    @ObservedObject var model: ReviewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            switch model.state {
            case .loading:
                ShimmerLines()
            case .result(let text):
                if let original = model.original {
                    originalSection(original)
                }
                ScrollView {
                    Text(text)
                        .font(.body)
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 360)
                .fixedSize(horizontal: false, vertical: true)
                if case .read = model.mode {
                    readActions(text)
                } else {
                    resultActions(text)
                }
            case .error(let message, let offerSettings):
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(message)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    if model.canRetry {
                        Button(action: model.onRetry) { Label(L.retry, systemImage: "arrow.clockwise") }
                    }
                    if offerSettings {
                        Button(model.settingsTitle, action: model.onOpenSettings)
                            .buttonStyle(.borderedProminent)
                    }
                }
                .controlSize(.regular)
            }
        }
        .padding(16)
        .frame(width: ReviewPanelController.width, alignment: .leading)
        // Blank parts of the card drag the panel; buttons and the selectable text keep their clicks.
        .background(WindowDragArea())
        .modifier(CardBackground(cornerRadius: 18))
        // Like a macOS window shadow: a faint contact edge plus a soft, wide spread.
        .shadow(color: .black.opacity(0.08), radius: 1, y: 0.5)
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .padding(ReviewPanelController.margin)
        .scaleEffect(model.shown ? 1 : 0.96, anchor: .top)
        .opacity(model.shown ? 1 : 0)
    }

    /// Icon, title (with the target language as a menu when translating) and a close button.
    private var header: some View {
        HStack(spacing: 6) {
            switch model.mode {
            case .read(let language, let screenshot):
                Image(systemName: screenshot ? "text.viewfinder" : "translate").foregroundStyle(Color.accentColor)
                Text(screenshot ? L.screenshotTranslateTo : L.readShort).font(.headline)
                languageMenu(language)
            case .translate(let language, let style):
                Image(systemName: "translate").foregroundStyle(Color.accentColor)
                Text(L.translateShort).font(.headline)
                languageMenu(language)
                styleMenu(style)
            }
            Spacer()
            if case .read = model.mode, !isError {
                Button {
                    model.pinned.toggle()
                    Preferences.pinTranslationCard = model.pinned
                } label: {
                    Image(systemName: model.pinned ? "pin.fill" : "pin")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(model.pinned ? Color.accentColor : .secondary)
                        .rotationEffect(.degrees(45))
                        .frame(width: 20, height: 20)
                        .background(.quaternary, in: Circle())
                }
                .buttonStyle(.plain)
                .help(model.pinned ? L.unpinCard : L.pinCard)
            }
            Button(action: model.onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(.quaternary, in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(L.closeHint)
        }
    }

    private var isError: Bool {
        if case .error = model.state { return true }
        return false
    }

    /// The target language as a menu; choosing one translates the same text again.
    private func languageMenu(_ language: TranslateLanguage) -> some View {
        Menu {
            ForEach(Languages.all) { option in
                Button {
                    model.onChangeLanguage(option)
                } label: {
                    if option == language {
                        Label("\(option.code) · \(option.displayName)", systemImage: "checkmark")
                    } else {
                        Text("\(option.code) · \(option.displayName)")
                    }
                }
            }
        } label: {
            Text(language.displayName).font(.headline)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(model.state == .loading)
    }

    /// How the translation sounds; choosing another translates the same text again. Lighter than the
    /// language, which matters more.
    private func styleMenu(_ style: TranslateStyle) -> some View {
        Menu {
            ForEach(TranslateStyle.allCases, id: \.self) { option in
                Button {
                    model.onChangeStyle(option)
                } label: {
                    if option == style {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Text(option.displayName)
                    }
                }
            }
        } label: {
            Text(style.displayName)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(model.state == .loading)
        .help(L.translateStyle)
    }

    /// The recognised text, smaller and muted, so the translation stays the focus.
    private func originalSection(_ original: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.originalText).font(.caption).foregroundStyle(.secondary)
            ScrollView {
                Text(original)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 120)
            .fixedSize(horizontal: false, vertical: true)
            Divider().padding(.top, 4)
        }
    }

    /// A translation to read: nothing to replace, so the main action copies the translation.
    private func readActions(_ text: String) -> some View {
        HStack(spacing: 8) {
            if let original = model.original {
                Button { model.copy(original) } label: {
                    if model.copied == original {
                        Label(L.copied, systemImage: "checkmark")
                    } else {
                        Label(L.copyOriginal, systemImage: "text.quote")
                    }
                }
            }
            Button(action: model.onRetry) {
                Image(systemName: "arrow.clockwise")
            }
            .help(L.regenerate)
            Spacer()
            Button { model.copy(text) } label: {
                HStack(spacing: 6) {
                    if model.copied == text {
                        Image(systemName: "checkmark")
                        Text(L.copied)
                    } else {
                        Text(L.copyTranslation)
                        Text("↩︎").opacity(0.7)
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
    }

    private func resultActions(_ text: String) -> some View {
        HStack(spacing: 8) {
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                model.onClose()
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .keyboardShortcut("c", modifiers: .command)
            .help(L.copyHint)
            Button(action: model.onRetry) {
                Image(systemName: "arrow.clockwise")
            }
            .help(L.regenerate)
            Spacer()
            Button {
                model.onReplace(text)
            } label: {
                HStack(spacing: 6) {
                    Text(L.replace)
                    Text("↩︎").opacity(0.7)
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
    }
}

/// Liquid Glass on macOS 26 and later; a material card with a hairline before that.
private struct CardBackground: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.separator))
        }
    }
}

/// Placeholder lines with a moving highlight while the AI works.
private struct ShimmerLines: View {
    @State private var phase: CGFloat = -1

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach([1.0, 0.92, 0.6], id: \.self) { fraction in
                GeometryReader { proxy in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(.quaternary)
                        .frame(width: proxy.size.width * fraction)
                        .overlay {
                            LinearGradient(
                                colors: [.clear, Color.accentColor.opacity(0.35), .clear],
                                startPoint: .leading, endPoint: .trailing
                            )
                            .frame(width: proxy.size.width * 0.5)
                            .offset(x: proxy.size.width * phase)
                            .mask(RoundedRectangle(cornerRadius: 4, style: .continuous).frame(width: proxy.size.width * fraction))
                        }
                        .clipped()
                }
                .frame(height: 10)
            }
        }
        .padding(.vertical, 4)
        .accessibilityLabel(L.working)
        .onAppear {
            withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1.2 }
        }
    }
}

/// Moves its window when dragged. `isMovableByWindowBackground` alone doesn't reach through the
/// SwiftUI hosting view on newer macOS releases, so the drag is started explicitly.
private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}
