import Foundation
import CoreLocation

extension CLLocationCoordinate2D {
    /// Tính khoảng cách theo mét giữa 2 tọa độ GPS thực.
    func distance(to other: CLLocationCoordinate2D) -> CLLocationDistance {
        let from = CLLocation(latitude: latitude, longitude: longitude)
        let to = CLLocation(latitude: other.latitude, longitude: other.longitude)
        return from.distance(from: to)
    }

    /// Tính góc phương vị (bearing, 0°..360°) từ điểm hiện tại tới điểm đích.
    func bearing(to destination: CLLocationCoordinate2D) -> CLLocationDirection {
        let lat1 = latitude * .pi / 180.0
        let lon1 = longitude * .pi / 180.0
        let lat2 = destination.latitude * .pi / 180.0
        let lon2 = destination.longitude * .pi / 180.0
        let dLon = lon2 - lon1

        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let radians = atan2(y, x)
        let degrees = radians * 180.0 / .pi
        return (degrees + 360.0).truncatingRemainder(dividingBy: 360.0)
    }

    /// Tính khoảng cách vuông góc ngắn nhất từ điểm hiện tại tới đoạn thẳng AB (mét).
    func distanceToSegment(start: CLLocationCoordinate2D, end: CLLocationCoordinate2D) -> CLLocationDistance {
        let p = CLLocation(latitude: latitude, longitude: longitude)
        let a = CLLocation(latitude: start.latitude, longitude: start.longitude)
        let b = CLLocation(latitude: end.latitude, longitude: end.longitude)

        let abDist = a.distance(from: b)
        if abDist < 0.5 {
            return p.distance(from: a)
        }

        // Chiếu phẳng cục bộ (chính xác cao ở khoảng cách vài km)
        let cosLat = cos(start.latitude * .pi / 180.0)
        let ax = 0.0, ay = 0.0
        let bx = (end.longitude - start.longitude) * cosLat * 111_320.0
        let by = (end.latitude - start.latitude) * 110_540.0
        let px = (longitude - start.longitude) * cosLat * 111_320.0
        let py = (latitude - start.latitude) * 110_540.0

        let abx = bx - ax
        let aby = by - ay
        let abLenSq = abx * abx + aby * aby
        guard abLenSq > 0 else { return p.distance(from: a) }

        let t = max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / abLenSq))
        let projX = ax + t * abx
        let projY = ay + t * aby
        return hypot(px - projX, py - projY)
    }
}

/// Bộ giải mã Encoded Polyline chuẩn cho Valhalla (precision = 6) và OSRM/Google (precision = 5).
enum PolylineDecoder {
    static func decode(_ encoded: String, precision: Int = 6) -> [CLLocationCoordinate2D] {
        var coordinates: [CLLocationCoordinate2D] = []
        let bytes = Array(encoded.utf8)
        let factor = pow(10.0, Double(precision))
        var index = 0
        var lat = 0
        var lon = 0

        while index < bytes.count {
            var result = 0
            var shift = 0
            var byte: Int
            repeat {
                guard index < bytes.count else { break }
                byte = Int(bytes[index]) - 63
                index += 1
                result |= (byte & 0x1F) << shift
                shift += 5
            } while byte >= 0x20
            let dLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
            lat += dLat

            result = 0
            shift = 0
            repeat {
                guard index < bytes.count else { break }
                byte = Int(bytes[index]) - 63
                index += 1
                result |= (byte & 0x1F) << shift
                shift += 5
            } while byte >= 0x20
            let dLon = (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
            lon += dLon

            coordinates.append(
                CLLocationCoordinate2D(
                    latitude: Double(lat) / factor,
                    longitude: Double(lon) / factor
                )
            )
        }
        return coordinates
    }

    /// Tính khoảng cách ngắn nhất từ một vị trí GPS tới toàn bộ tuyến đường (mét).
    static func minimumDistance(from point: CLLocationCoordinate2D, to polyline: [CLLocationCoordinate2D]) -> CLLocationDistance {
        guard polyline.count >= 2 else {
            return polyline.first.map { point.distance(to: $0) } ?? .greatestFiniteMagnitude
        }
        var minDist = CLLocationDistance.greatestFiniteMagnitude
        for i in 0..<(polyline.count - 1) {
            let d = point.distanceToSegment(start: polyline[i], end: polyline[i + 1])
            if d < minDist {
                minDist = d
            }
        }
        return minDist
    }
}

/// Định dạng khoảng cách & thời gian chuẩn tiếng Việt cho giao diện dẫn đường.
enum NavigationFormatter {
    static func formatDistance(_ meters: Double) -> String {
        if meters < 1000 {
            let rounded = max(10, Int((meters / 10.0).rounded()) * 10)
            return "\(rounded) m"
        } else if meters < 10_000 {
            return String(format: "%.1f km", meters / 1000.0)
        } else {
            return String(format: "%.0f km", meters / 1000.0)
        }
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(1, Int((seconds / 60.0).rounded()))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours) giờ \(minutes) phút"
        }
        return "\(minutes) phút"
    }

    static func formatETA(from seconds: TimeInterval) -> String {
        let etaDate = Date().addingTimeInterval(seconds)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: etaDate)
    }
}
