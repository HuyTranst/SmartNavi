import Foundation
import WatchConnectivity
import Combine

/// Quản lý đồng bộ thời gian thực giữa iPhone và Apple Watch bằng WatchConnectivity.
/// Hỗ trợ gửi chỉ dẫn rẽ, ETA, tốc độ và cảnh báo rung Camera phạt nguội (200m).
@MainActor
final class WatchConnectivityManager: NSObject, ObservableObject {
    @Published private(set) var isSupported: Bool = WCSession.isSupported()
    @Published private(set) var isPaired: Bool = false
    @Published private(set) var isWatchAppInstalled: Bool = false
    @Published private(set) var isReachable: Bool = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var statusMessage: String = "Đang kiểm tra kết nối Apple Watch..."

    override init() {
        super.init()
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else {
            statusMessage = "Thiết bị không hỗ trợ WatchConnectivity."
            return
        }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    /// Đồng bộ trạng thái dẫn đường sang Apple Watch (kể cả khi khóa màn hình qua ApplicationContext).
    func sendNavigationState(
        phase: NavigationPhase,
        maneuver: RouteManeuver?,
        distanceToTurn: Double,
        remainingDistance: Double,
        eta: String,
        speedKmh: Double,
        activeCamera: ActiveSpeedCameraAlert?
    ) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        var payload: [String: Any] = [
            "phase": phase.rawValue,
            "maneuverSymbol": maneuver?.type.symbolName ?? "arrow.up",
            "maneuverAction": maneuver?.type.vietnameseAction ?? "Đi thẳng",
            "streetName": maneuver?.streetName ?? "",
            "distanceToTurn": distanceToTurn,
            "remainingDistance": remainingDistance,
            "eta": eta,
            "speedKmh": Int(speedKmh.rounded()),
            "timestamp": Date().timeIntervalSince1970
        ]

        if let cam = activeCamera {
            payload["cameraAlertName"] = cam.camera.name
            payload["cameraDistance"] = Int(cam.distanceMeters.rounded())
            payload["cameraSpeedLimit"] = cam.camera.speedLimitKmh ?? 0
        }

        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        try? session.updateApplicationContext(payload)
        lastSyncDate = Date()
    }

    /// Gửi lệnh rung khẩn cấp sang Apple Watch khi cách Camera phạt nguội <= 200m.
    func sendSpeedCameraAlert(camera: SpeedCamera, distanceMeters: Double) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let payload: [String: Any] = [
            "event": "speed_camera_alert",
            "cameraAlertName": camera.name,
            "cameraDistance": Int(distanceMeters.rounded()),
            "cameraSpeedLimit": camera.speedLimitKmh ?? 0,
            "haptic": "warning",
            "timestamp": Date().timeIntervalSince1970
        ]

        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        } else {
            session.transferUserInfo(payload)
        }
        lastSyncDate = Date()
    }

    /// Gửi rung nhẹ sang Apple Watch khi sắp đến điểm rẽ (<= 100m).
    func sendTurnHapticHint(maneuver: RouteManeuver, distanceMeters: Double) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }

        let payload: [String: Any] = [
            "event": "turn_haptic",
            "maneuverSymbol": maneuver.type.symbolName,
            "maneuverAction": maneuver.type.vietnameseAction,
            "streetName": maneuver.streetName,
            "distanceToTurn": distanceMeters,
            "haptic": "turn"
        ]
        session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
    }

    func sendArrivalAlert(destinationName: String) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let payload: [String: Any] = [
            "event": "arrived",
            "phase": NavigationPhase.arrived.rawValue,
            "streetName": destinationName,
            "haptic": "success"
        ]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        try? session.updateApplicationContext(payload)
    }

    /// Gửi tín hiệu kiểm tra rung thử sang Apple Watch từ màn hình Kết nối Apple Watch.
    func sendTestVibration() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let payload: [String: Any] = [
            "event": "speed_camera_alert",
            "cameraAlertName": "Kiểm tra rung Camera 200m",
            "cameraDistance": 200,
            "cameraSpeedLimit": 50,
            "haptic": "warning"
        ]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        } else {
            session.transferUserInfo(payload)
        }
        lastSyncDate = Date()
    }

    private func refreshSessionState(isPaired: Bool, isWatchAppInstalled: Bool, isReachable: Bool) {
        self.isPaired = isPaired
        self.isWatchAppInstalled = isWatchAppInstalled
        self.isReachable = isReachable

        if !isPaired {
            statusMessage = "Chưa ghép nối Apple Watch với iPhone này."
        } else if !isWatchAppInstalled {
            statusMessage = "Đã ghép nối Apple Watch, nhưng chưa cài ứng dụng SMART NAVI trên đồng hồ. (Lưu ý: TrollStore không hỗ trợ cài app watchOS trực tiếp — cần ký bằng Xcode/Apple Developer để cài lên Watch)."
        } else if isReachable {
            statusMessage = "Đã kết nối trực tiếp với Apple Watch."
        } else {
            statusMessage = "Apple Watch đã ghép nối (đồng bộ nền qua ApplicationContext)."
        }
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.refreshSessionState(isPaired: paired, isWatchAppInstalled: installed, isReachable: reachable)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.refreshSessionState(isPaired: paired, isWatchAppInstalled: installed, isReachable: reachable)
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.refreshSessionState(isPaired: paired, isWatchAppInstalled: installed, isReachable: reachable)
        }
    }
}
