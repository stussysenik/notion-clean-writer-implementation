import SwiftUI
import UIKit

/// Bridge for toolbar actions that need the live selection (which a `String` binding
/// cannot carry). The representable registers its text view here; the screen calls in.
@MainActor
final class EditorController {
    weak var textView: GlowCaretTextView?
    /// Set by the representable so programmatic edits flow back into the binding
    /// and retrigger highlighting (UIKit does not call the delegate for them).
    var onProgrammaticChange: ((String) -> Void)?

    /// Wraps the current selection in `~~...~~`, or unwraps it if already wrapped.
    func toggleStrikethrough() {
        guard let textView, let text = textView.text else { return }
        let selection = textView.selectedRange
        guard selection.length > 0 else { return }

        let whole = text as NSString
        let selected = whole.substring(with: selection)
        let newText: String
        let newSelection: NSRange
        if selected.hasPrefix("~~"), selected.hasSuffix("~~"), selected.count >= 4 {
            let inner = String(selected.dropFirst(2).dropLast(2))
            newText = whole.replacingCharacters(in: selection, with: inner)
            newSelection = NSRange(location: selection.location, length: selection.length - 4)
        } else {
            newText = whole.replacingCharacters(in: selection, with: "~~\(selected)~~")
            newSelection = NSRange(location: selection.location, length: selection.length + 4)
        }
        textView.text = newText
        textView.selectedRange = newSelection
        onProgrammaticChange?(newText)
    }
}

/// SwiftUI wrapper over `GlowCaretTextView` (TextKit 2). Provides a two-way binding to
/// the document text, runs POS + syntax analysis off the main thread on a debounced
/// edit signal, and applies attributed styling without moving the caret.
struct HighlightingTextView: UIViewRepresentable {
    @Binding var text: String
    var theme: EditorTheme
    var controller: EditorController?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> GlowCaretTextView {
        let view = GlowCaretTextView(usingTextLayoutManager: true) // force TextKit 2
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textColor = theme.text
        view.caretColor = theme.cursor
        view.font = EditorTypography.body
        view.autocorrectionType = .yes
        view.keyboardDismissMode = .interactive
        view.textContainerInset = UIEdgeInsets(top: 16, left: 12, bottom: 16, right: 12)
        view.text = text
        view.typingAttributes = context.coordinator.baseAttributes(for: theme)

        controller?.textView = view
        controller?.onProgrammaticChange = { [weak view, weak coordinator = context.coordinator] newText in
            guard let view, let coordinator else { return }
            coordinator.parent.text = newText
            coordinator.highlightNow(view)
        }

        context.coordinator.highlightNow(view)
        return view
    }

    func updateUIView(_ uiView: GlowCaretTextView, context: Context) {
        context.coordinator.parent = self

        // External text change (pull from Notion, Magic Clean) — set without
        // disturbing the caret, then restyle immediately.
        if uiView.text != text {
            let selection = uiView.selectedRange
            uiView.text = text
            uiView.selectedRange = NSRange(
                location: min(selection.location, (text as NSString).length),
                length: 0
            )
            context.coordinator.highlightNow(uiView)
        }

        // Live recolor when the theme changes.
        if uiView.caretColor != theme.cursor {
            uiView.caretColor = theme.cursor
            uiView.typingAttributes = context.coordinator.baseAttributes(for: theme)
            context.coordinator.highlightNow(uiView)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: HighlightingTextView
        private var highlightTask: Task<Void, Never>?

        init(_ parent: HighlightingTextView) {
            self.parent = parent
        }

        func baseAttributes(for theme: EditorTheme) -> [NSAttributedString.Key: Any] {
            [
                .foregroundColor: theme.text,
                .font: EditorTypography.body,
            ]
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            scheduleHighlight(textView)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            (textView as? GlowCaretTextView)?.refreshGlowCaret()
        }

        /// Immediate highlight (no debounce) — used on load, external set, theme change.
        func highlightNow(_ textView: UITextView) {
            let snapshot = textView.text ?? ""
            apply(
                pos: POSAnalyzer.analyze(snapshot),
                syntax: SyntaxStyler.tokens(in: snapshot),
                expecting: snapshot,
                theme: parent.theme,
                to: textView
            )
        }

        /// Debounced highlight: analysis runs off-main; application happens on main.
        private func scheduleHighlight(_ textView: UITextView) {
            highlightTask?.cancel()
            let snapshot = textView.text ?? ""
            let theme = parent.theme
            highlightTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(280))
                if Task.isCancelled { return }
                let (pos, syntax) = await Task.detached(priority: .utility) {
                    (POSAnalyzer.analyze(snapshot), SyntaxStyler.tokens(in: snapshot))
                }.value
                if Task.isCancelled { return }
                self?.apply(pos: pos, syntax: syntax, expecting: snapshot, theme: theme, to: textView)
            }
        }

        /// Applies styling in layers: base → POS colors → syntax (headings, strikes).
        /// Syntax wins over POS so struck text always reads as struck. Never moves the caret.
        private func apply(
            pos: [POSToken],
            syntax: [SyntaxToken],
            expecting snapshot: String,
            theme: EditorTheme,
            to textView: UITextView
        ) {
            // Drop results if the text changed while analysis was in flight.
            guard textView.text == snapshot else { return }
            let storage = textView.textStorage
            let length = storage.length
            guard length > 0 else { return }
            let fullRange = NSRange(location: 0, length: length)

            let selection = textView.selectedRange
            storage.beginEditing()

            storage.addAttribute(.foregroundColor, value: theme.text, range: fullRange)
            storage.addAttribute(.font, value: EditorTypography.body, range: fullRange)
            storage.removeAttribute(.strikethroughStyle, range: fullRange)

            for token in pos where NSMaxRange(token.range) <= length {
                storage.addAttribute(.foregroundColor, value: theme.color(for: token.kind), range: token.range)
            }

            for token in syntax where NSMaxRange(token.range) <= length {
                switch token.kind {
                case .headingMarker(let level):
                    storage.addAttribute(.font, value: EditorTypography.heading(level), range: token.range)
                    storage.addAttribute(.foregroundColor, value: theme.dimmed, range: token.range)
                case .headingText(let level):
                    storage.addAttribute(.font, value: EditorTypography.heading(level), range: token.range)
                    storage.addAttribute(.foregroundColor, value: theme.text, range: token.range)
                case .strikeMarker:
                    storage.addAttribute(.foregroundColor, value: theme.dimmed.withAlphaComponent(0.22), range: token.range)
                case .strikeText:
                    storage.addAttribute(.foregroundColor, value: theme.dimmed, range: token.range)
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: token.range)
                }
            }

            storage.endEditing()
            textView.selectedRange = selection
        }
    }
}

/// The type scale. Body tracks Dynamic Type; headings are fixed steps above it.
enum EditorTypography {
    static var body: UIFont { .preferredFont(forTextStyle: .body) }

    static func heading(_ level: Int) -> UIFont {
        switch level {
        case 1: .systemFont(ofSize: 26, weight: .bold)
        case 2: .systemFont(ofSize: 22, weight: .bold)
        default: .systemFont(ofSize: 19, weight: .semibold)
        }
    }
}
