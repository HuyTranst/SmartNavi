import Foundation
import CoreLocation
import Combine

/// Quản lý GPS thực tế bằng CoreLocation, hỗ trợ chạy nền khi khóa màn hình và lọc sai số GPS.
@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published private(set) var currentLocation: CLLocation?
    @Published private(set) var currentHeading: CLHeading?
    @Published private(set) var speedKmh: Double = 0
    @Published private(set) var course: CLLocationDirection = 0
    @Published private(set) var currentStreetName: String = "Đang xác định vị trí..."
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var isGPSLost: Bool = false
    @Published private(set) var horizontalAccuracy: CLLocationAccuracy = -1
    @Published private(set) var lastErrorMessage: String?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var lastGeocodeLocation: CLLocation?
    private var lastGeocodeTime: Date = .distantPast
    private var lastValidFixDate: Date?
    private var gpsWatchdogTimer: Timer?

    /// Ngưỡng sai số tối đa chấp nhận cho dẫn đường (mét).
    private let maxAcceptableAccuracy: CLLocationAccuracy = 65.0

    var currentCoordinate: CLLocationCoordinate2D? {
        currentLocation?.coordinate
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.distanceFilter = 3 // mét
        manager.headingFilter = 5 // độ
        authorizationStatus = manager.authorizationStatus
    }

    /// Yêu cầu quyền vị trí khi sử dụng ứng dụng.
    func requestWhenInUseAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    /// Yêu cầu quyền vị trí nền khi người dùng bật chế độ dẫn đường khóa màn hình.
    func requestAlwaysAuthorization() {
        manager.requestAlwaysAuthorization()
    }

    /// Bắt đầu cập nhật GPS liên tục.
    func startUpdatingLocation(enableBackground: Bool = false) {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        configureBackgroundUpdates(enabled: enableBackground)
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
        startWatchdog()
    }

    /// Bật/tắt chế độ GPS chạy nền đúng chuẩn Apple.
    func configureBackgroundUpdates(enabled: Bool) {
        guard Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") != nil else { return }
        manager.allowsBackgroundLocationUpdates = enabled
        manager.pausesLocationUpdatesAutomatically = !enabled
        manager.showsBackgroundLocationIndicator = enabled
    }

    /// Dừng cập nhật GPS khi không cần thiết để tiết kiệm pin.
    func stopUpdatingLocation() {
        configureBackgroundUpdates(enabled: false)
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
        gpsWatchdogTimer?.invalidate()
        gpsWatchdogTimer = nil
    }

    /// Kiểm tra vị trí có đủ độ chính xác để dẫn đường / tính lại tuyến hay không.
    func isReliableForNavigation(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy > 0 && location.horizontalAccuracy <= maxAcceptableAccuracy
    }

    private func startWatchdog() {
        gpsWatchdogTimer?.invalidate()
        gpsWatchdogTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let lastFix = self.lastValidFixDate {
                    self.isGPSLost = Date().timeIntervalSince(lastFix) > 15.0
                }
            }
        }
    }

    private func reverseGeocodeIfNeeded(_ location: CLLocation) {
        let now = Date()
        if now.timeIntervalSince(lastGeocodeTime) < 8.0 { return }
        if let prev = lastGeocodeLocation, location.distance(from: prev) < 35.0 { return }

        lastGeocodeTime = now
        lastGeocodeLocation = location

        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            Task { @MainActor [weak self] in
                guard let self, let placemark = placemarks?.first else { return }
                let components = [
                    placemark.thoroughfare,
                    placemark.subLocality,
                    placemark.locality
                ].compactMap { $0 }.filter { !$0.isEmpty }
                if !components.isEmpty {
                    self.currentStreetName = components.joined(separator: ", ")
                }
            }
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.lastErrorMessage = nil
                self.manager.startUpdatingLocation()
                if CLLocationManager.headingAvailable() {
                    self.manager.startUpdatingHeading()
                }
            case .denied, .restricted:
                self.lastErrorMessage = "Quyền truy cập GPS đã bị từ chối. Vui lòng bật trong Cài đặt iPhone."
                self.isGPSLost = true
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        // Bỏ qua điểm quá cũ (> 10 giây) hoặc tọa độ lỗi
        guard latest.horizontalAccuracy > 0, abs(latest.timestamp.timeIntervalSinceNow) < 10 else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.currentLocation = latest
            self.horizontalAccuracy = latest.horizontalAccuracy
            self.lastValidFixDate = Date()
            self.isGPSLost = false
            self.lastErrorMessage = nil

            // Tốc độ thực tế (m/s -> km/h), lọc nhiễu khi đứng yên
            let rawSpeed = max(0, latest.speed) * 3.6
            self.speedKmh = rawSpeed < 2.0 ? 0 : rawSpeed

            if latest.course >= 0 && latest.speed > 1.0 {
                self.course = latest.course
            }

            self.reverseGeocodeIfNeeded(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.currentHeading = newHeading
            if self.speedKmh < 3.0 {
                self.course = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let clError = error as? CLError, clError.code == .locationUnknown {
                self.isGPSLost = true
            } else {
                self.lastErrorMessage = "Lỗi GPS: \(error.localizedDescription)"
            }
        }
    }
}
