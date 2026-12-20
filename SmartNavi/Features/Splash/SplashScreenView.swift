import SwiftUI

/// Màn hình khởi động (Splash Screen) phong cách GPS Navigation cao cấp.
struct SplashScreenView: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.07, blue: 0.13),
                    Color(red: 0.07, green: 0.16, blue: 0.30)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(AppTheme.primaryBlue.opacity(0.18))
                        .frame(width: 144, height: 144)
                        .scaleEffect(pulse ? 1.18 : 0.92)
                        .animation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true), value: pulse)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.primaryBlue, AppTheme.primaryCyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 96, height: 96)
                        .shadow(color: AppTheme.primaryBlue.opacity(0.55), radius: 18, x: 0, y: 8)

                    Image(systemName: "location.north.fill")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundColor(.white)
                        .rotationEffect(.degrees(25))
                }

                VStack(spacing: 8) {
                    Text("SMART NAVI")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .tracking(2.5)
                        .foregroundColor(.white)

                    Text("Dẫn đường GPS Thông minh tại Việt Nam")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.75))
                }

                HStack(spacing: 10) {
                    Label("Xe máy & Ô tô", systemImage: "scooter")
                    Text("•")
                    Label("Camera 200m", systemImage: "camera.metering.center.weighted")
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(AppTheme.primaryCyan)
                .padding(.top, 8)
            }
        }
        .onAppear { pulse = true }
    }
}
