import SwiftUI

/// Hệ thống màu sắc và kiểu chữ chuẩn GPS Navigation cao cấp cho SMART NAVI.
/// Hỗ trợ đầy đủ Dark Mode và Light Mode.
enum AppTheme {
    // Màu chủ đạo xanh dương GPS hiện đại
    static let primaryBlue = Color(red: 0.09, green: 0.52, blue: 0.98)
    static let primaryCyan = Color(red: 0.05, green: 0.78, blue: 0.96)
    static let routePrimary = Color(red: 0.11, green: 0.56, blue: 1.0)
    static let routeAlternate = Color(red: 0.45, green: 0.53, blue: 0.64)

    // Màu trạng thái giao thông & cảnh báo
    static let successGreen = Color(red: 0.13, green: 0.77, blue: 0.45)
    static let warningAmber = Color(red: 0.98, green: 0.66, blue: 0.12)
    static let dangerRed = Color(red: 0.95, green: 0.26, blue: 0.28)
    static let cameraPurple = Color(red: 0.62, green: 0.34, blue: 0.98)

    // Bề mặt thích ứng Dark / Light Mode
    static var surfacePrimary: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.07, green: 0.09, blue: 0.13, alpha: 0.96)
                : UIColor(red: 0.98, green: 0.99, blue: 1.00, alpha: 0.96)
        })
    }

    static var surfaceSecondary: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.12, green: 0.15, blue: 0.21, alpha: 0.95)
                : UIColor(red: 0.93, green: 0.95, blue: 0.98, alpha: 0.95)
        })
    }

    static var cardBorder: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor.black.withAlphaComponent(0.08)
        })
    }

    static var textPrimary: Color {
        Color(uiColor: .label)
    }

    static var textSecondary: Color {
        Color(uiColor: .secondaryLabel)
    }

    // Kiểu chữ dễ đọc khi lái xe
    static let navDistanceFont = Font.system(size: 32, weight: .bold, design: .rounded)
    static let navStreetFont = Font.system(size: 20, weight: .semibold, design: .default)
    static let speedFont = Font.system(size: 28, weight: .heavy, design: .rounded)
    static let etaFont = Font.system(size: 22, weight: .bold, design: .rounded)
}

/// Modifier dùng chung cho các thẻ nổi trên bản đồ.
struct FloatingCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(AppTheme.surfacePrimary)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func floatingCard(cornerRadius: CGFloat = 20) -> some View {
        modifier(FloatingCardStyle(cornerRadius: cornerRadius))
    }
}
