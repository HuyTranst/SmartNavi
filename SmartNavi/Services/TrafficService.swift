import Foundation
import CoreLocation

/// Quản lý cảnh báo giao thông & báo cáo sự cố cộng đồng cục bộ (Ùn tắc, Tai nạn, Đường ngập, Giới hạn tốc độ, Camera).
@MainActor
final class TrafficService: ObservableObject {
    @Published private(set) var nearbyIncidents: [TrafficIncident] = []

    /// Lọc các sự cố giao thông trong bán kính gần vị trí hiện tại (mặc định 2 km).
    func refreshNearbyIncidents(
        from allIncidents: [TrafficIncident],
        around location: CLLocation?,
        radiusMeters: Double = 2000
    ) {
        guard let location else {
            nearbyIncidents = allIncidents
            return
        }
        nearbyIncidents = allIncidents
            .filter { location.coordinate.distance(to: $0.coordinate.coordinate) <= radiusMeters }
            .sorted {
                location.coordinate.distance(to: $0.coordinate.coordinate) <
                location.coordinate.distance(to: $1.coordinate.coordinate)
            }
    }

    func reportIncident(
        type: TrafficIncidentType,
        title: String,
        description: String,
        coordinate: CLLocationCoordinate2D,
        speedLimitKmh: Int? = nil,
        dataStore: LocalDataStore
    ) {
        let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? type.displayName
            : title.trimmingCharacters(in: .whitespacesAndNewlines)

        let incident = TrafficIncident(
            type: type,
            title: finalTitle,
            description: description,
            coordinate: GeoPoint(coordinate),
            speedLimitKmh: speedLimitKmh
        )
        dataStore.addTrafficIncident(incident)
    }
}
