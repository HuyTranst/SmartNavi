import Foundation
import CoreLocation
import UIKit

/// Trạng thái cảnh báo Camera phạt nguội đang hoạt động (khi xe tiến vào vùng <= 200m).
struct ActiveSpeedCameraAlert: Identifiable, Equatable {
    let id: UUID
    let camera: SpeedCamera
    let distanceMeters: Double
    let isOverspeeding: Bool
}

/// Giám sát các điểm Camera phạt nguội do người dùng tự lưu trên máy.
/// Khi cách camera <= 200m (hoặc bán kính cấu hình), phát cảnh báo giọng nói, rung iPhone và gửi lệnh rung sang Apple Watch.
@MainActor
final class SpeedCameraAlertService: ObservableObject {
    @Published private(set) var activeAlert: ActiveSpeedCameraAlert?

    private var alertedCameraIDs: Set<UUID> = []
    private let notificationHaptic = UINotificationFeedbackGenerator()
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)

    /// Đánh giá vị trí GPS hiện tại với danh sách Camera phạt nguội đã lưu.
    /// Trả về `(camera, distance)` nếu vừa kích hoạt cảnh báo mới để gửi rung sang Apple Watch.
    func evaluate(
        location: CLLocation,
        speedKmh: Double,
        cameras: [SpeedCamera],
        isEnabled: Bool,
        defaultRadiusMeters: Double,
        voiceService: VoiceGuidanceService
    ) -> (SpeedCamera, Double)? {
        guard isEnabled, !cameras.isEmpty else {
            activeAlert = nil
            return nil
        }

        var nearestCamera: SpeedCamera?
        var nearestDistance = CLLocationDistance.greatestFiniteMagnitude

        for camera in cameras {
            let dist = location.coordinate.distance(to: camera.coordinate.coordinate)
            let radius = camera.alertRadiusMeters > 0 ? camera.alertRadiusMeters : defaultRadiusMeters

            // Giải phóng trạng thái đã cảnh báo khi người dùng đã đi xa > radius + 120m
            if dist > radius + 120 {
                alertedCameraIDs.remove(camera.id)
            }

            if dist <= radius && dist < nearestDistance {
                nearestDistance = dist
                nearestCamera = camera
            }
        }

        guard let camera = nearestCamera else {
            activeAlert = nil
            return nil
        }

        let isOverspeed = camera.speedLimitKmh.map { speedKmh > Double($0) + 3.0 } ?? false
        activeAlert = ActiveSpeedCameraAlert(
            id: camera.id,
            camera: camera,
            distanceMeters: nearestDistance,
            isOverspeeding: isOverspeed
        )

        // Nếu camera này chưa phát cảnh báo trong lượt tiếp cận hiện tại -> Rung + Giọng nói + Apple Watch
        if !alertedCameraIDs.contains(camera.id) {
            alertedCameraIDs.insert(camera.id)
            triggerLocalHaptic()
            voiceService.announceSpeedCamera(camera: camera, distanceMeters: nearestDistance)
            return (camera, nearestDistance)
        }
        return nil
    }

    func reset() {
        activeAlert = nil
        alertedCameraIDs.removeAll()
    }

    private func triggerLocalHaptic() {
        notificationHaptic.prepare()
        notificationHaptic.notificationOccurred(.warning)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.heavyImpact.impactOccurred(intensity: 1.0)
        }
    }
}
