import UIKit

/// A `UITextView` (TextKit 2) that renders a custom blinking, glowing caret.
///
/// Proves the highest-risk part of the design: that `caretRect(for:)` can be
/// overridden under the TextKit 2 layout stack. We widen the caret and drive a
/// `CALayer` halo (shadow-based glow) that mirrors the caret position and blinks.
final class GlowCaretTextView: UITextView {

    /// Width of the custom caret, fatter than the system hairline.
    private let caretWidth: CGFloat = 3

    private let glowLayer = CALayer()
    private var blinkInstalled = false

    var caretColor: UIColor = EditorTheme.default.cursor {
        didSet {
            tintColor = caretColor
            glowLayer.backgroundColor = caretColor.cgColor
            glowLayer.shadowColor = caretColor.cgColor
        }
    }

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        configureGlowLayer()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureGlowLayer()
    }

    private func configureGlowLayer() {
        glowLayer.backgroundColor = caretColor.cgColor
        glowLayer.cornerRadius = caretWidth / 2
        glowLayer.shadowColor = caretColor.cgColor
        glowLayer.shadowRadius = 5
        glowLayer.shadowOpacity = 0.9
        glowLayer.shadowOffset = .zero
        glowLayer.isHidden = true
        layer.addSublayer(glowLayer)
    }

    /// The custom caret geometry. Computed without recursing through the override.
    private func customCaretRect(for position: UITextPosition) -> CGRect {
        var rect = super.caretRect(for: position)
        rect.size.width = caretWidth
        return rect
    }

    override func caretRect(for position: UITextPosition) -> CGRect {
        customCaretRect(for: position)
    }

    // MARK: Glow tracking

    /// Repositions and shows/hides the glow caret based on the current selection.
    func refreshGlowCaret() {
        let collapsed = selectedTextRange?.isEmpty ?? false
        guard isFirstResponder, collapsed, let end = selectedTextRange?.end else {
            glowLayer.isHidden = true
            return
        }

        let rect = customCaretRect(for: end)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glowLayer.frame = rect
        glowLayer.isHidden = false
        CATransaction.commit()

        installBlinkIfNeeded()
    }

    private func installBlinkIfNeeded() {
        guard !blinkInstalled else { return }
        blinkInstalled = true
        let blink = CABasicAnimation(keyPath: "opacity")
        blink.fromValue = 1.0
        blink.toValue = 0.15
        blink.duration = 0.6
        blink.autoreverses = true
        blink.repeatCount = .infinity
        blink.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        glowLayer.add(blink, forKey: "blink")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        refreshGlowCaret()
    }

    @discardableResult
    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        refreshGlowCaret()
        return result
    }

    @discardableResult
    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        glowLayer.isHidden = true
        return result
    }
}
