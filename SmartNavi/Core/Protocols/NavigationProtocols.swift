import Foundation
import CoreLocation

/// Giao thức định tuyến giúp dễ dàng thay thế nhà cung cấp (Valhalla, OSRM, GraphHopper, MapKit...).
protocol RoutingProvider: Sendable {
    var providerName: String { get }
    var supportsVietnamMotorbike: Bool { get }

    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType
    ) async throws -> [NavigationRoute]
}

/// Giao thức tìm kiếm địa điểm (OSM Nominatim, MapKit LocalSearch, Overpass POI...).
protocol SearchProvider: Sendable {
    func searchPlaces(query: String, near center: CLLocationCoordinate2D?) async throws -> [PlaceResult]
    func searchNearby(category: POICategory, around center: CLLocationCoordinate2D, radiusMeters: Double) async throws -> [PlaceResult]
}

/// Giao thức quản lý nhà cung cấp bản đồ (OSM Tile, Apple Standard, Satellite...).
protocol MapProvider: Sendable {
    var styleName: String { get }
    var tileURLTemplate: String? { get }
}

/// Giao thức giọng nói chỉ đường tiếng Việt.
@MainActor
protocol VoiceGuidanceProtocol: AnyObject {
    var isMuted: Bool { get set }
    var volume: Float { get set }
    func speak(_ text: String, priority: VoicePriority)
    func stopSpeaking()
}
