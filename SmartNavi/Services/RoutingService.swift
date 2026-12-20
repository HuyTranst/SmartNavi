import Foundation
import CoreLocation
import MapKit

enum RoutingError: LocalizedError {
    case invalidURL
    case networkError(String)
    case noRouteFound
    case motorbikeNotSupportedByProvider(String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Địa chỉ máy chủ định tuyến không hợp lệ."
        case .networkError(let msg):
            return "Không thể kết nối dịch vụ định tuyến: \(msg)"
        case .noRouteFound:
            return "Không tìm thấy tuyến đường phù hợp giữa hai điểm."
        case .motorbikeNotSupportedByProvider(let name):
            return "\(name) không hỗ trợ định tuyến xe máy đầy đủ tại Việt Nam."
        case .decodingFailed:
            return "Dữ liệu tuyến đường trả về không hợp lệ."
        }
    }
}

// MARK: - 1. Valhalla Routing Provider (Ưu tiên hàng đầu cho Xe máy tại Việt Nam)

/// Valhalla hỗ trợ trực tiếp `costing: "motorcycle"` (tôn trọng biển cấm xe máy/cao tốc tại VN),
/// `auto`, `bicycle`, `pedestrian`, tuyến thay thế và chỉ dẫn tiếng Việt `vi-VN`.
final class ValhallaRoutingProvider: RoutingProvider, @unchecked Sendable {
    let providerName = "Valhalla OpenStreetMap"
    let supportsVietnamMotorbike = true

    private let endpointURL: String
    private let session: URLSession

    init(endpointURL: String = "https://valhalla1.openstreetmap.de/route") {
        let trimmed = endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        self.endpointURL = trimmed.isEmpty ? "https://valhalla1.openstreetmap.de/route" : trimmed
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 18
        config.httpAdditionalHeaders = [
            "User-Agent": "SmartNavi-iOS/1.0 (https://github.com/HuyTranst/SmartNavi)",
            "Content-Type": "application/json"
        ]
        self.session = URLSession(configuration: config)
    }

    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType
    ) async throws -> [NavigationRoute] {
        guard let url = URL(string: endpointURL) else { throw RoutingError.invalidURL }

        var costingOptions: [String: Any] = [:]
        if vehicle == .motorbike {
            // Tránh cao tốc cấm xe máy tại Việt Nam, ưu tiên đường quốc lộ/nội đô cho xe máy
            costingOptions["motorcycle"] = [
                "use_highways": 0.25,
                "use_trails": 0.15,
                "top_speed": 60
            ]
        }

        let payload: [String: Any] = [
            "locations": [
                ["lat": origin.latitude, "lon": origin.longitude],
                ["lat": destination.latitude, "lon": destination.longitude]
            ],
            "costing": vehicle.valhallaCosting,
            "costing_options": costingOptions,
            "alternates": 2,
            "directions_options": [
                "units": "kilometers",
                "language": "vi-VN"
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw RoutingError.networkError("Valhalla HTTP \(status)")
        }

        let decoded = try JSONDecoder().decode(ValhallaResponse.self, from: data)
        var routes: [NavigationRoute] = []

        if let mainRoute = parseTrip(decoded.trip, vehicle: vehicle, index: 0) {
            routes.append(mainRoute)
        }
        if let alternates = decoded.alternates {
            for (idx, alt) in alternates.enumerated() {
                if let route = parseTrip(alt.trip, vehicle: vehicle, index: idx + 1) {
                    routes.append(route)
                }
            }
        }

        guard !routes.isEmpty else { throw RoutingError.noRouteFound }
        return routes
    }

    private func parseTrip(_ trip: ValhallaTrip, vehicle: VehicleType, index: Int) -> NavigationRoute? {
        guard let leg = trip.legs.first else { return nil }
        let coords = PolylineDecoder.decode(leg.shape, precision: 6)
        guard coords.count >= 2 else { return nil }

        let maneuvers: [RouteManeuver] = leg.maneuvers.map { m in
            let safeIndex = min(max(0, m.begin_shape_index), coords.count - 1)
            let street = m.street_names?.first ?? ""
            return RouteManeuver(
                instruction: m.instruction,
                streetName: street,
                distanceMeters: m.length * 1000.0,
                durationSeconds: m.time,
                type: mapValhallaManeuverType(m.type),
                location: GeoPoint(coords[safeIndex]),
                beginShapeIndex: m.begin_shape_index,
                endShapeIndex: m.end_shape_index
            )
        }

        let mainStreet = maneuvers.first(where: { !$0.streetName.isEmpty })?.streetName ?? "Tuyến đường \(index + 1)"
        let title = index == 0 ? "Tuyến tối ưu • \(mainStreet)" : "Tuyến thay thế \(index) • \(mainStreet)"

        return NavigationRoute(
            summary: title,
            providerName: providerName,
            vehicle: vehicle,
            distanceMeters: trip.summary.length * 1000.0,
            durationSeconds: trip.summary.time,
            coordinates: coords.map { GeoPoint($0) },
            maneuvers: maneuvers,
            warningMessage: nil
        )
    }

    private func mapValhallaManeuverType(_ type: Int) -> ManeuverType {
        switch type {
        case 1, 2, 3: return .depart
        case 4, 5, 6: return .arrive
        case 7, 8: return .straight
        case 9: return .slightRight
        case 10: return .right
        case 11: return .sharpRight
        case 12, 13: return .uTurn
        case 14: return .sharpLeft
        case 15: return .left
        case 16: return .slightLeft
        case 26, 27: return .roundabout
        default: return .straight
        }
    }

    private struct ValhallaResponse: Decodable {
        let trip: ValhallaTrip
        let alternates: [ValhallaAlternate]?
    }

    private struct ValhallaAlternate: Decodable {
        let trip: ValhallaTrip
    }

    private struct ValhallaTrip: Decodable {
        let legs: [ValhallaLeg]
        let summary: ValhallaSummary
    }

    private struct ValhallaSummary: Decodable {
        let length: Double // km
        let time: Double   // seconds
    }

    private struct ValhallaLeg: Decodable {
        let shape: String
        let maneuvers: [ValhallaManeuver]
    }

    private struct ValhallaManeuver: Decodable {
        let type: Int
        let instruction: String
        let length: Double
        let time: Double
        let begin_shape_index: Int
        let end_shape_index: Int
        let street_names: [String]?
    }
}

// MARK: - 2. OSRM Routing Provider (Dự phòng khi Valhalla gián đoạn)

final class OSRMRoutingProvider: RoutingProvider, @unchecked Sendable {
    let providerName = "OSRM OpenStreetMap"
    let supportsVietnamMotorbike = false

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        self.session = URLSession(configuration: config)
    }

    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType
    ) async throws -> [NavigationRoute] {
        let profile: String
        switch vehicle {
        case .car, .motorbike: profile = "driving"
        case .bicycle: profile = "bike"
        case .walking: profile = "foot"
        }

        let urlString = String(
            format: "https://router.project-osrm.org/route/v1/%@/%.6f,%.6f;%.6f,%.6f?overview=full&geometries=polyline&steps=true&alternatives=true",
            profile, origin.longitude, origin.latitude, destination.longitude, destination.latitude
        )
        guard let url = URL(string: urlString) else { throw RoutingError.invalidURL }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw RoutingError.networkError("OSRM không phản hồi")
        }

        let decoded = try JSONDecoder().decode(OSRMResponse.self, from: data)
        let warning: String? = (vehicle == .motorbike)
            ? "Đang dùng tuyến dự phòng OSRM (hồ sơ ô tô). Vui lòng chú ý biển cấm xe máy trên đường cao tốc."
            : nil

        let routes: [NavigationRoute] = decoded.routes.enumerated().compactMap { idx, r in
            let coords = PolylineDecoder.decode(r.geometry, precision: 5)
            guard coords.count >= 2 else { return nil }
            let steps = r.legs.first?.steps ?? []
            let maneuvers: [RouteManeuver] = steps.map { s in
                let loc = CLLocationCoordinate2D(latitude: s.maneuver.location[1], longitude: s.maneuver.location[0])
                let type = mapOSRMManeuver(type: s.maneuver.type, modifier: s.maneuver.modifier)
                let street = s.name.isEmpty ? "Đường phía trước" : s.name
                let instruction = "\(type.vietnameseAction) vào \(street)"
                return RouteManeuver(
                    instruction: instruction,
                    streetName: street,
                    distanceMeters: s.distance,
                    durationSeconds: s.duration,
                    type: type,
                    location: GeoPoint(loc)
                )
            }
            return NavigationRoute(
                summary: idx == 0 ? "Tuyến OSRM chính" : "Tuyến OSRM thay thế \(idx)",
                providerName: providerName,
                vehicle: vehicle,
                distanceMeters: r.distance,
                durationSeconds: r.duration,
                coordinates: coords.map { GeoPoint($0) },
                maneuvers: maneuvers,
                warningMessage: warning
            )
        }
        guard !routes.isEmpty else { throw RoutingError.noRouteFound }
        return routes
    }

    private func mapOSRMManeuver(type: String, modifier: String?) -> ManeuverType {
        if type == "depart" { return .depart }
        if type == "arrive" { return .arrive }
        if type == "roundabout" || type == "rotary" { return .roundabout }
        switch modifier {
        case "right": return .right
        case "slight right": return .slightRight
        case "sharp right": return .sharpRight
        case "left": return .left
        case "slight left": return .slightLeft
        case "sharp left": return .sharpLeft
        case "uturn": return .uTurn
        default: return .straight
        }
    }

    private struct OSRMResponse: Decodable {
        let routes: [OSRMRoute]
    }
    private struct OSRMRoute: Decodable {
        let geometry: String
        let distance: Double
        let duration: Double
        let legs: [OSRMLeg]
    }
    private struct OSRMLeg: Decodable {
        let steps: [OSRMStep]
    }
    private struct OSRMStep: Decodable {
        let name: String
        let distance: Double
        let duration: Double
        let maneuver: OSRMManeuver
    }
    private struct OSRMManeuver: Decodable {
        let type: String
        let modifier: String?
        let location: [Double]
    }
}

// MARK: - 3. GraphHopper Routing Provider (Khi người dùng cung cấp API Key trong Cài đặt)

final class GraphHopperRoutingProvider: RoutingProvider, @unchecked Sendable {
    let providerName = "GraphHopper"
    let supportsVietnamMotorbike = true

    private let apiKey: String
    private let session: URLSession

    init(apiKey: String) {
        self.apiKey = apiKey
        self.session = URLSession.shared
    }

    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType
    ) async throws -> [NavigationRoute] {
        let profile: String
        switch vehicle {
        case .motorbike: profile = "car" // GraphHopper Cloud dùng custom_model cho xe máy
        case .car: profile = "car"
        case .bicycle: profile = "bike"
        case .walking: profile = "foot"
        }

        let urlString = String(
            format: "https://graphhopper.com/api/1/route?point=%.6f,%.6f&point=%.6f,%.6f&profile=%@&locale=vi&points_encoded=true&key=%@",
            origin.latitude, origin.longitude, destination.latitude, destination.longitude, profile, apiKey
        )
        guard let url = URL(string: urlString) else { throw RoutingError.invalidURL }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw RoutingError.networkError("GraphHopper HTTP error")
        }

        let decoded = try JSONDecoder().decode(GHResponse.self, from: data)
        let routes = decoded.paths.enumerated().compactMap { idx, path -> NavigationRoute? in
            let coords = PolylineDecoder.decode(path.points, precision: 5)
            guard coords.count >= 2 else { return nil }
            let maneuvers = path.instructions.map { inst in
                let coordIdx = min(max(0, inst.interval.first ?? 0), coords.count - 1)
                return RouteManeuver(
                    instruction: inst.text,
                    streetName: inst.street_name ?? "",
                    distanceMeters: inst.distance,
                    durationSeconds: Double(inst.time) / 1000.0,
                    type: mapGHSign(inst.sign),
                    location: GeoPoint(coords[coordIdx])
                )
            }
            return NavigationRoute(
                summary: idx == 0 ? "Tuyến GraphHopper chính" : "Tuyến thay thế \(idx)",
                providerName: providerName,
                vehicle: vehicle,
                distanceMeters: path.distance,
                durationSeconds: Double(path.time) / 1000.0,
                coordinates: coords.map { GeoPoint($0) },
                maneuvers: maneuvers,
                warningMessage: vehicle == .motorbike ? "GraphHopper Cloud miễn phí không tách riêng luật cấm xe máy cao tốc VN." : nil
            )
        }
        guard !routes.isEmpty else { throw RoutingError.noRouteFound }
        return routes
    }

    private func mapGHSign(_ sign: Int) -> ManeuverType {
        switch sign {
        case -3: return .sharpLeft
        case -2: return .left
        case -1: return .slightLeft
        case 0: return .straight
        case 1: return .slightRight
        case 2: return .right
        case 3: return .sharpRight
        case 4: return .arrive
        case 6: return .roundabout
        case -98, -8: return .uTurn
        default: return .straight
        }
    }

    private struct GHResponse: Decodable { let paths: [GHPath] }
    private struct GHPath: Decodable {
        let distance: Double
        let time: Int
        let points: String
        let instructions: [GHInstruction]
    }
    private struct GHInstruction: Decodable {
        let text: String
        let street_name: String?
        let distance: Double
        let time: Int
        let sign: Int
        let interval: [Int]
    }
}

// MARK: - 4. Apple MapKit Fallback (Chỉ dùng cho Ô tô & Đi bộ — không giả lập Xe máy)

final class MapKitRoutingProvider: RoutingProvider, @unchecked Sendable {
    let providerName = "Apple MapKit"
    let supportsVietnamMotorbike = false

    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType
    ) async throws -> [NavigationRoute] {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.requestsAlternateRoutes = true

        switch vehicle {
        case .walking:
            request.transportType = .walking
        case .car, .motorbike, .bicycle:
            request.transportType = .automobile
        }

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()
        let warning: String? = (vehicle == .motorbike)
            ? "Apple MapKit không hỗ trợ định tuyến xe máy tại Việt Nam. Đang hiển thị tuyến ô tô dự phòng — vui lòng chú ý đường cấm xe máy."
            : nil

        return response.routes.enumerated().map { idx, mkRoute in
            let count = mkRoute.polyline.pointCount
            var coords = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: count)
            mkRoute.polyline.getCoordinates(&coords, range: NSRange(location: 0, length: count))

            let maneuvers = mkRoute.steps.filter { !$0.instructions.isEmpty }.map { step in
                let c = step.polyline.coordinate
                return RouteManeuver(
                    instruction: step.instructions,
                    streetName: step.instructions,
                    distanceMeters: step.distance,
                    durationSeconds: 0,
                    type: .straight,
                    location: GeoPoint(c)
                )
            }
            return NavigationRoute(
                summary: mkRoute.name.isEmpty ? "Tuyến Apple Maps \(idx + 1)" : mkRoute.name,
                providerName: providerName,
                vehicle: vehicle,
                distanceMeters: mkRoute.distance,
                durationSeconds: mkRoute.expectedTravelTime,
                coordinates: coords.map { GeoPoint($0) },
                maneuvers: maneuvers,
                warningMessage: warning
            )
        }
    }
}

// MARK: - Routing Service Coordinator

/// Điều phối định tuyến thông minh cho Việt Nam:
/// 1) Valhalla (Hỗ trợ thực sự xe máy tại VN + tiếng Việt)
/// 2) GraphHopper (Nếu người dùng đã cấu hình API Key)
/// 3) OSRM (Dự phòng OpenStreetMap)
/// 4) Apple MapKit (Dự phòng cuối cùng kèm cảnh báo rõ nếu đang chọn xe máy)
final class RoutingService: @unchecked Sendable {
    func calculateRoutes(
        from origin: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        vehicle: VehicleType,
        settings: AppSettings
    ) async throws -> [NavigationRoute] {
        var providers: [RoutingProvider] = [
            ValhallaRoutingProvider(endpointURL: settings.customValhallaURL)
        ]

        let ghKey = settings.graphHopperAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ghKey.isEmpty {
            providers.append(GraphHopperRoutingProvider(apiKey: ghKey))
        }

        providers.append(OSRMRoutingProvider())
        providers.append(MapKitRoutingProvider())

        var lastError: Error = RoutingError.noRouteFound
        for provider in providers {
            do {
                let routes = try await provider.calculateRoutes(from: origin, to: destination, vehicle: vehicle)
                if !routes.isEmpty {
                    return routes
                }
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }
}
