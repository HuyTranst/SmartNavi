import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Cấu trúc dữ liệu chia sẻ giữa ứng dụng SMART NAVI và Dynamic Island / Lock Screen Live Activity.
@available(iOS 16.1, *)
struct NavigationActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var maneuverSymbol: String
        var instruction: String
        var distanceToTurnText: String
        var remainingDistanceText: String
        var etaText: String
        var isRerouting: Bool
        var activeCameraName: String?
    }

    var destinationName: String
}
#endif
