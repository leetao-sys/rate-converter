import SwiftUI
import UIKit

extension Color {
    /// 由 "#RRGGBB" 构造
    init(hex: String) {
        let cleaned = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// 配色与尺寸，对应桌面版的 Ui.cs，同时适配浅色与深色外观
enum Theme {
    static let accent = dynamic(light: "#3B6FE0", dark: "#7AA2F7")
    static let text = Color(uiColor: .label)
    static let sub = Color(uiColor: .secondaryLabel)
    static let muted = Color(uiColor: .tertiaryLabel)
    static let page = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let line = Color(uiColor: .separator)
    static let warn = dynamic(light: "#C2410C", dark: "#FB923C")
    static let error = dynamic(light: "#DC2626", dark: "#F87171")

    static let cornerRadius: CGFloat = 14
    static let badgeSize: CGFloat = 36

    private static func dynamic(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            let cleaned = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
            var value: UInt64 = 0
            Scanner(string: cleaned).scanHexInt64(&value)
            return UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// 货币圆形徽标
struct CurrencyBadge: View {
    let code: String
    var size: CGFloat = Theme.badgeSize

    var body: some View {
        let symbol = CurrencyCatalog.symbol(code)
        Text(symbol)
            .font(.system(size: fontSize(symbol), weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: size, height: size)
            .background(CurrencyCatalog.color(code), in: Circle())
    }

    private func fontSize(_ symbol: String) -> CGFloat {
        switch symbol.count {
        case 0, 1: return size * 0.42
        case 2: return size * 0.35
        default: return size * 0.29
        }
    }
}
