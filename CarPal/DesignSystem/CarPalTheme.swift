import SwiftUI

enum AppTheme: String, CaseIterable {
    case light, dark
    static let key = "appearance.theme"
    var scheme: ColorScheme { self == .dark ? .dark : .light }
}

enum CarPalColor {
    nonisolated private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { @Sendable traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let canvas = pair(0xEFF3F7, 0x0C1016)
    static let canvasHighlight = pair(0xF8FAFC, 0x101820)
    static let surface = pair(0xFFFFFF, 0x1B222C)
    static let ink = pair(0x101C27, 0xF6FAFF)
    static let secondaryInk = pair(0x465565, 0xB7C4D1)
    static let accent = pair(0x006B89, 0x75E0FF)
    static let accentPressed = pair(0x00516A, 0x55BDDE)
    static let onAccent = pair(0xFFFFFF, 0x07131B)
    static let petrol = pair(0x006B66, 0x71E2CF)
    static let banner = pair(0x164456, 0x173544)
    static let ready = pair(0x08753F, 0x60E698)
    static let warning = pair(0x915500, 0xFFCF73)
    static let danger = pair(0xB12631, 0xFF8784)
    static let hairline = ink.opacity(0.12)
    static let studio = pair(0x869BAF, 0x476175)
}

enum CarPalSpacing {
    static let xSmall: CGFloat = 6
    static let small: CGFloat = 10
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let xLarge: CGFloat = 32
}

enum CarPalRadius {
    static let control: CGFloat = 14
    static let card: CGFloat = 22
    static let hero: CGFloat = 28
}

extension Font {
    static let carPalEyebrow = Font.system(.caption, design: .rounded, weight: .bold)
    static let carPalTitle = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    static let carPalSection = Font.system(.title3, design: .rounded, weight: .bold)
    static let carPalMetric = Font.system(.title2, design: .rounded, weight: .heavy)
    static let carPalBody = Font.system(.body, design: .rounded, weight: .regular)
}

struct CarPalCanvas: View {
    var body: some View {
        LinearGradient(
            colors: [
                CarPalColor.canvasHighlight,
                CarPalColor.canvas,
                CarPalColor.canvas.opacity(0.92)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

