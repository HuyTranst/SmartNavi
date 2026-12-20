import SwiftUI

/// Giao diện dẫn đường GPS thời gian thực (HUD trên + Thanh điều khiển dưới).
struct ActiveNavigationTopBanner: View {
    @ObservedObject var navigationManager: NavigationManager

    var body: some View {
        HStack(spacing: 16) {
            // Mũi tên hướng rẽ tiếp theo
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 68, height: 68)
                Image(systemName: navigationManager.nextManeuver?.type.symbolName ?? "arrow.up")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                if navigationManager.phase == .rerouting {
                    Text("Đang tính lại tuyến...")
                        .font(.title3.bold())
                        .foregroundColor(.yellow)
                } else {
                    Text(NavigationFormatter.formatDistance(navigationManager.distanceToNextManeuver))
                        .font(AppTheme.navDistanceFont)
                        .foregroundColor(.white)
                }

                Text(
                    navigationManager.nextManeuver?.streetName.isEmpty == false
                        ? navigationManager.nextManeuver!.streetName
                        : (navigationManager.nextManeuver?.instruction ?? "Đi thẳng theo tuyến đường")
                )
                .font(AppTheme.navStreetFont)
                .foregroundColor(.white.opacity(0.95))
                .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.36, blue: 0.84),
                    Color(red: 0.07, green: 0.50, blue: 0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.32), radius: 14, x: 0, y: 6)
    }
}

/// Thanh điều khiển dưới khi đang dẫn đường: ETA, Quãng đường còn lại, Tốc độ, Tạm dừng/Tiếp tục, Tắt tiếng, Kết thúc.
struct ActiveNavigationBottomBar: View {
    @ObservedObject var navigationManager: NavigationManager
    @ObservedObject var voiceService: VoiceGuidanceService
    let currentSpeedKmh: Double

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                // Tốc độ thực tế km/h
                VStack(spacing: 0) {
                    Text("\(Int(currentSpeedKmh.rounded()))")
                        .font(AppTheme.speedFont)
                        .foregroundColor(navigationManager.isOverspeedWarning ? AppTheme.dangerRed : AppTheme.textPrimary)
                    Text("km/h")
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                }
                .frame(width: 68, height: 60)
                .background(
                    navigationManager.isOverspeedWarning
                        ? AppTheme.dangerRed.opacity(0.16)
                        : AppTheme.surfaceSecondary
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // ETA & Quãng đường còn lại
                VStack(alignment: .leading, spacing: 4) {
                    Text(NavigationFormatter.formatDuration(navigationManager.remainingDurationSeconds))
                        .font(AppTheme.etaFont)
                        .foregroundColor(AppTheme.successGreen)
                    Text("\(NavigationFormatter.formatDistance(navigationManager.remainingDistanceMeters)) • Đến lúc \(navigationManager.etaString)")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                }
                .padding(.leading, 6)

                Spacer()

                // Nút bật/tắt giọng nói
                Button {
                    voiceService.isMuted.toggle()
                } label: {
                    Image(systemName: voiceService.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.title3)
                        .frame(width: 48, height: 48)
                        .background(voiceService.isMuted ? AppTheme.warningAmber.opacity(0.2) : AppTheme.surfaceSecondary)
                        .foregroundColor(voiceService.isMuted ? AppTheme.warningAmber : AppTheme.primaryBlue)
                        .clipShape(Circle())
                }
            }

            HStack(spacing: 12) {
                // Tạm dừng / Tiếp tục
                Button {
                    if navigationManager.phase == .paused {
                        navigationManager.resumeNavigation()
                    } else {
                        navigationManager.pauseNavigation()
                    }
                } label: {
                    Label(
                        navigationManager.phase == .paused ? "Tiếp tục" : "Tạm dừng",
                        systemImage: navigationManager.phase == .paused ? "play.fill" : "pause.fill"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(AppTheme.surfaceSecondary)
                    .foregroundColor(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }

                // Kết thúc hành trình
                Button {
                    navigationManager.stopNavigation(completed: false)
                } label: {
                    Label("Kết thúc", systemImage: "xmark.octagon.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppTheme.dangerRed)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
            }
        }
        .padding(16)
        .floatingCard(cornerRadius: 24)
    }
}
