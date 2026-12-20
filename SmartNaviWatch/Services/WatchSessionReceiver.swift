import Foundation
import WatchConnectivity
import WatchKit

/// Nhận dữ liệu dẫn đường và lệnh rung cảnh báo Camera phạt nguội (200m) từ iPhone trên Apple Watch.
@MainActor
final class WatchSessionReceiver: NSObject, ObservableObject {
    @Published var phase: String = "idle"
    @Published var maneuverSymbol: String = "arrow.up"
    @Published var maneuverAction: String = "Sẵn sàng"
    @Published var streetName: String = "Mở SMART NAVI trên iPhone"
    @Published var distanceToTurn: Double = 0
    @Published var remainingDistance: Double = 0
    @Published var eta: String = "--:--"
    @Published var speedKmh: Int = 0
    @Published var cameraAlertName: String?
    @Published var cameraDistance: Int?
    @Published var cameraSpeedLimit: Int?
    @Published var isConnectedToPhone: Bool = false

    override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    private func applyPayload(_ payload: [String: Any]) {
        if let p = payload["phase"] as? String { phase = p }
        if let sym = payload["maneuverSymbol"] as? String { maneuverSymbol = sym }
        if let act = payload["maneuverAction"] as? String { maneuverAction = act }
        if let street = payload["streetName"] as? String { streetName = street }
        if let dTurn = payload["distanceToTurn"] as? Double { distanceToTurn = dTurn }
        if let dRem = payload["remainingDistance"] as? Double { remainingDistance = dRem }
        if let e = payload["eta"] as? String { eta = e }
        if let spd = payload["speedKmh"] as? Int { speedKmh = spd }

        if let camName = payload["cameraAlertName"] as? String {
            cameraAlertName = camName
            cameraDistance = payload["cameraDistance"] as? Int
            cameraSpeedLimit = payload["cameraSpeedLimit"] as? Int
        } else if payload["event"] == nil {
            cameraAlertName = nil
            cameraDistance = nil
            cameraSpeedLimit = nil
        }

        // Kích hoạt rung trên Apple Watch theo loại sự kiện
        if let haptic = payload["haptic"] as? String {
            switch haptic {
            case "warning":
                // Rung mạnh 2 nhịp cảnh báo Camera phạt nguội 200m
                WKInterfaceDevice.current().play(.notification)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    WKInterfaceDevice.current().play(.retry)
                }
            case "turn":
                WKInterfaceDevice.current().play(.directionUp)
            case "success":
                WKInterfaceDevice.current().play(.success)
            default:
                break
            }
        }
    }
}

extension WatchSessionReceiver: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.isConnectedToPhone = reachable
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.isConnectedToPhone = reachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        Task { @MainActor [weak self] in
            self?.applyPayload(message)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        Task { @MainActor [weak self] in
            self?.applyPayload(applicationContext)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        Task { @MainActor [weak self] in
            self?.applyPayload(userInfo)
        }
    }
}
