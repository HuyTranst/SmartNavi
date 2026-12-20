import Foundation
import CoreLocation
import MapKit

/// Dịch vụ tìm kiếm địa điểm thực tế tại Việt Nam:
/// Hỗ trợ tọa độ trực tiếp, OpenStreetMap Nominatim (địa chỉ/tên đường VN) và Apple MapKit MKLocalSearch (POI xung quanh).
final class SearchService: SearchProvider, @unchecked Sendable {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.httpAdditionalHeaders = [
            "User-Agent": "SmartNavi-iOS/1.0 (https://github.com/HuyTranst/SmartNavi)",
            "Accept-Language": "vi-VN,vi;q=0.9"
        ]
        self.session = URLSession(configuration: config)
    }

    /// Tìm kiếm địa chỉ, tên đường, địa điểm hoặc tọa độ (ví dụ: 10.7769, 106.7009).
    func searchPlaces(query: String, near center: CLLocationCoordinate2D?) async throws -> [PlaceResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // 1. Kiểm tra người dùng nhập trực tiếp tọa độ (lat, lon)
        if let directCoord = parseCoordinate(from: trimmed) {
            let dist = center.map { $0.distance(to: directCoord) }
            return [
                PlaceResult(
                    name: String(format: "Tọa độ %.5f, %.5f", directCoord.latitude, directCoord.longitude),
                    address: "Vị trí theo tọa độ GPS",
                    coordinate: GeoPoint(directCoord),
                    category: nil,
                    distanceMeters: dist
                )
            ]
        }

        // 2. Gọi song song Apple MapKit LocalSearch và OpenStreetMap Nominatim (ưu tiên Việt Nam)
        async let mapKitResults = searchWithMapKit(query: trimmed, near: center, category: nil)
        async let nominatimResults = searchWithNominatim(query: trimmed, near: center)

        let combined = (try? await mapKitResults) ?? []
        let osm = (try? await nominatimResults) ?? []

        var merged = deduplicatePlaces(combined + osm)
        if let center {
            merged.sort { ($0.distanceMeters ?? .greatestFiniteMagnitude) < ($1.distanceMeters ?? .greatestFiniteMagnitude) }
            // Giữ ưu tiên kết quả khớp tên gần đầu nếu khoảng cách chênh lệch nhỏ
            _ = center
        }
        return Array(merged.prefix(25))
    }

    /// Tìm kiếm 9 danh mục địa điểm xung quanh (Trạm xăng, Trạm sạc, Đổi pin, Bệnh viện, Nhà thuốc, ATM, Nhà hàng, Cà phê, Bãi đỗ xe).
    func searchNearby(category: POICategory, around center: CLLocationCoordinate2D, radiusMeters: Double = 5000) async throws -> [PlaceResult] {
        var allResults: [PlaceResult] = []
        for keyword in category.searchKeywords.prefix(2) {
            if let results = try? await searchWithMapKit(query: keyword, near: center, category: category, radiusMeters: radiusMeters) {
                allResults.append(contentsOf: results)
            }
        }

        // Bổ sung từ Nominatim nếu MapKit ít kết quả (đặc biệt với trạm đổi pin / trạm sạc VN)
        if allResults.count < 5 {
            if let osmResults = try? await searchWithNominatim(
                query: category.searchKeywords.first ?? category.displayName,
                near: center,
                category: category
            ) {
                allResults.append(contentsOf: osmResults)
            }
        }

        var unique = deduplicatePlaces(allResults)
        unique.sort { ($0.distanceMeters ?? .greatestFiniteMagnitude) < ($1.distanceMeters ?? .greatestFiniteMagnitude) }
        return Array(unique.prefix(20))
    }

    // MARK: - Private Helpers

    private func parseCoordinate(from text: String) -> CLLocationCoordinate2D? {
        let cleaned = text.replacingOccurrences(of: " ", with: "")
        let parts = cleaned.split(separator: ",")
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private func searchWithMapKit(
        query: String,
        near center: CLLocationCoordinate2D?,
        category: POICategory?,
        radiusMeters: Double = 15_000
    ) async throws -> [PlaceResult] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let center {
            request.region = MKCoordinateRegion(
                center: center,
                latitudinalMeters: radiusMeters * 2,
                longitudinalMeters: radiusMeters * 2
            )
        }
        let search = MKLocalSearch(request: request)
        let response = try await search.start()
        return response.mapItems.compactMap { item in
            let coord = item.placemark.coordinate
            let addressParts = [
                item.placemark.subThoroughfare,
                item.placemark.thoroughfare,
                item.placemark.subLocality,
                item.placemark.locality,
                item.placemark.administrativeArea
            ].compactMap { $0 }.filter { !$0.isEmpty }
            let address = addressParts.isEmpty ? (item.placemark.title ?? "Việt Nam") : addressParts.joined(separator: ", ")
            let dist = center.map { $0.distance(to: coord) }
            return PlaceResult(
                name: item.name ?? query,
                address: address,
                coordinate: GeoPoint(coord),
                category: category,
                distanceMeters: dist
            )
        }
    }

    private struct NominatimItem: Decodable {
        let display_name: String
        let lat: String
        let lon: String
        let name: String?
    }

    private func searchWithNominatim(
        query: String,
        near center: CLLocationCoordinate2D?,
        category: POICategory? = nil
    ) async throws -> [PlaceResult] {
        var components = URLComponents(string: "https://nominatim.openstreetmap.org/search")!
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "countrycodes", value: "vn"),
            URLQueryItem(name: "limit", value: "12"),
            URLQueryItem(name: "accept-language", value: "vi")
        ]
        if let center {
            let delta = 0.25
            let viewbox = "\(center.longitude - delta),\(center.latitude + delta),\(center.longitude + delta),\(center.latitude - delta)"
            items.append(URLQueryItem(name: "viewbox", value: viewbox))
        }
        components.queryItems = items

        guard let url = components.url else { return [] }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return [] }

        let decoded = try JSONDecoder().decode([NominatimItem].self, from: data)
        return decoded.compactMap { item in
            guard let lat = Double(item.lat), let lon = Double(item.lon) else { return nil }
            let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            let shortName = (item.name?.isEmpty == false)
                ? item.name!
                : (item.display_name.split(separator: ",").first.map(String.init) ?? item.display_name)
            return PlaceResult(
                name: shortName,
                address: item.display_name,
                coordinate: GeoPoint(coord),
                category: category,
                distanceMeters: center.map { $0.distance(to: coord) }
            )
        }
    }

    private func deduplicatePlaces(_ places: [PlaceResult]) -> [PlaceResult] {
        var result: [PlaceResult] = []
        for place in places {
            let isDuplicate = result.contains { existing in
                existing.coordinate.coordinate.distance(to: place.coordinate.coordinate) < 40
                    && existing.name.caseInsensitiveCompare(place.name) == .orderedSame
            }
            if !isDuplicate {
                result.append(place)
            }
        }
        return result
    }
}
