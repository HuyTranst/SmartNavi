import XCTest
import CoreLocation
@testable import SmartNavi

final class SmartNaviTests: XCTestCase {
    func testPolyline6Decoding() {
        // Giải mã một đoạn polyline6 hợp lệ
        let encoded = "_p~iF~ps|U_ulLnnqC_mqNvxq`@"
        let coords = PolylineDecoder.decode(encoded, precision: 5)
        XCTAssertEqual(coords.count, 3)
        XCTAssertEqual(coords[0].latitude, 38.5, accuracy: 0.01)
        XCTAssertEqual(coords[0].longitude, -120.2, accuracy: 0.01)
    }

    func testDistanceCalculationInVietnam() {
        // Khoảng cách từ Nhà thờ Đức Bà đến Chợ Bến Thành (TP.HCM) ~ 1.1 km
        let notreDame = CLLocationCoordinate2D(latitude: 10.779785, longitude: 106.699018)
        let benThanh = CLLocationCoordinate2D(latitude: 10.772517, longitude: 106.698021)
        let dist = notreDame.distance(to: benThanh)
        XCTAssertGreaterThan(dist, 700)
        XCTAssertLessThan(dist, 1200)
    }

    func testNavigationFormatter() {
        XCTAssertEqual(NavigationFormatter.formatDistance(196), "200 m")
        XCTAssertEqual(NavigationFormatter.formatDistance(1550), "1.6 km")
        XCTAssertEqual(NavigationFormatter.formatDuration(3660), "1 giờ 1 phút")
        XCTAssertEqual(NavigationFormatter.formatDuration(420), "7 phút")
    }

    func testMinimumDistanceToPolyline() {
        let line = [
            CLLocationCoordinate2D(latitude: 10.7700, longitude: 106.7000),
            CLLocationCoordinate2D(latitude: 10.7800, longitude: 106.7000)
        ]
        let onLine = CLLocationCoordinate2D(latitude: 10.7750, longitude: 106.7000)
        let offLine = CLLocationCoordinate2D(latitude: 10.7750, longitude: 106.7010)

        XCTAssertLessThan(PolylineDecoder.minimumDistance(from: onLine, to: line), 5.0)
        XCTAssertGreaterThan(PolylineDecoder.minimumDistance(from: offLine, to: line), 80.0)
    }
}
