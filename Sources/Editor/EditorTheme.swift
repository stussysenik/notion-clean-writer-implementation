import UIKit

/// A color preset for the editor. Stored as hex components so the value is `Sendable`
/// (UIColor is not) and can be carried across concurrency boundaries; `UIColor`
/// instances are materialized on demand on the main actor.
struct EditorTheme: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let backgroundHex: UInt32
    let textHex: UInt32
    let nounHex: UInt32
    let verbHex: UInt32
    let adjectiveHex: UInt32
    let cursorHex: UInt32

    var background: UIColor { UIColor(rgb: backgroundHex) }
    var text: UIColor { UIColor(rgb: textHex) }
    var noun: UIColor { UIColor(rgb: nounHex) }
    var verb: UIColor { UIColor(rgb: verbHex) }
    var adjective: UIColor { UIColor(rgb: adjectiveHex) }
    var cursor: UIColor { UIColor(rgb: cursorHex) }

    /// Struck-through text and syntax markers render dimmed against the base text.
    var dimmed: UIColor { text.withAlphaComponent(0.38) }

    func color(for kind: POSKind) -> UIColor {
        switch kind {
        case .noun: noun
        case .verb: verb
        case .adjective: adjective
        }
    }
}

extension EditorTheme {
    /// iA-Writer-flavored default: paper white, near-black ink, muted POS accents.
    static let paper = EditorTheme(
        id: "paper", name: "Paper",
        backgroundHex: 0xFFFFFF, textHex: 0x1F1F1F,
        nounHex: 0x0F6BD7, verbHex: 0xC2410C, adjectiveHex: 0x7C3AED,
        cursorHex: 0x2383E2
    )

    static let blueprint = EditorTheme(
        id: "blueprint", name: "Blueprint",
        backgroundHex: 0x0E1726, textHex: 0xCBD5E1,
        nounHex: 0x38BDF8, verbHex: 0xFB923C, adjectiveHex: 0xA78BFA,
        cursorHex: 0x38BDF8
    )

    static let midnight = EditorTheme(
        id: "midnight", name: "Midnight",
        backgroundHex: 0x000000, textHex: 0xE5E7EB,
        nounHex: 0x60A5FA, verbHex: 0xF472B6, adjectiveHex: 0x34D399,
        cursorHex: 0xF472B6
    )

    static let all: [EditorTheme] = [.paper, .blueprint, .midnight]
    static let `default`: EditorTheme = .paper
}

extension UIColor {
    /// Builds a color from a 0xRRGGBB integer.
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
