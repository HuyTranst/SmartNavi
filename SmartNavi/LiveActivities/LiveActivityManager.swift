import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Quản lý Live Activities và Dynamic Island trên iPhone tương thích (iOS 16.1+).
@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isActivityActive: Bool = false
    @Published private(set) var statusNote: String = "Sẵn sàng"

    #if canImport(ActivityKit)
    private var currentActivityStorage: Any?
    #endif

    func startActivity(
        destinationName: String,
        maneuver: RouteManeuver?,
        distanceToTurn: Double,
        remainingDistance: Double,
        eta: String
    ) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.1, *) else {
            statusNote = "Live Activities yêu cầu iOS 16.1 trở lên."
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            statusNote = "Live Activities đang bị tắt trong Cài đặt iPhone hoặc bị hạn chế khi cài qua TrollStore."
            return
        }

        let attributes = NavigationActivityAttributes(destinationName: destinationName)
        let state = NavigationActivityAttributes.ContentState(
            maneuverSymbol: maneuver?.type.symbolName ?? "arrow.up",
            instruction: maneuver?.streetName.isEmpty == false ? maneuver!.streetName : (maneuver?.type.vietnameseAction ?? "Đi thẳng"),
            distanceToTurnText: NavigationFormatter.formatDistance(distanceToTurn),
            remainingDistanceText: NavigationFormatter.formatDistance(remainingDistance),
            etaText: eta,
            isRerouting: false,
            activeCameraName: nil
        )

        do {
            let activity: Activity<NavigationActivityAttributes>
            if #available(iOS 16.2, *) {
                activity = try Activity.request(
                    attributes: attributes,
                    content: .init(state: state, staleDate: nil),
                    pushType: nil
                )
            } else {
                activity = try Activity.request(
                    attributes: attributes,
                    contentState: state,
                    pushType: nil
                )
            }
            currentActivityStorage = activity
            isActivityActive = true
            statusNote = "Đang hiển thị trên Dynamic Island / Màn hình khóa"
        } catch {
            isActivityActive = false
            statusNote = "Không thể khởi chạy Live Activity: \(error.localizedDescription)"
        }
        #else
        statusNote = "Thiết bị không hỗ trợ ActivityKit."
        #endif
    }

    func updateActivity(
        maneuver: RouteManeuver?,
        distanceToTurn: Double,
        remainingDistance: Double,
        eta: String,
        isRerouting: Bool,
        activeCameraName: String?
    ) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.1, *),
              let activity = currentActivityStorage as? Activity<NavigationActivityAttributes> else { return }

        let state = NavigationActivityAttributes.ContentState(
            maneuverSymbol: maneuver?.type.symbolName ?? "arrow.up",
            instruction: isRerouting
                ? "Đang tính lại tuyến..."
                : (maneuver?.streetName.isEmpty == false ? maneuver!.streetName : (maneuver?.type.vietnameseAction ?? "Đi thẳng")),
            distanceToTurnText: NavigationFormatter.formatDistance(distanceToTurn),
            remainingDistanceText: NavigationFormatter.formatDistance(remainingDistance),
            etaText: eta,
            isRerouting: isRerouting,
            activeCameraName: activeCameraName
        )

        Task {
            if #available(iOS 16.2, *) {
                await activity.update(.init(state: state, staleDate: nil))
            } else {
                await activity.update(using: state)
            }
        }
        #endif
    }

    func endActivity() {
        #if canImport(ActivityKit)
        guard #available(iOS 16.1, *),
              let activity = currentActivityStorage as? Activity<NavigationActivityAttributes> else { return }
        currentActivityStorage = nil
        isActivityActive = false
        Task {
            if #available(iOS 16.2, *) {
                await activity.end(nil, dismissalPolicy: .immediate)
            } else {
                await activity.end(dismissalPolicy: .immediate)
            }
        }
        #endif
    }
}
