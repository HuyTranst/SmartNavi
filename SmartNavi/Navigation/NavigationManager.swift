import Foundation
import CoreLocation
import Combine
import UIKit

/// Bộ điều phối dẫn đường GPS thời gian thực của SMART NAVI.
/// Quản lý định tuyến, bước rẽ tiếp theo, ETA, phát hiện lệch tuyến chống nhiễu GPS, giọng nói, Apple Watch và Live Activity.
@MainActor
final class NavigationManager: ObservableObject {
    @Published var phase: NavigationPhase = .idle
    @Published var selectedVehicle: VehicleType = .motorbike
    @Published var destination: PlaceResult?
    @Published var candidateRoutes: [NavigationRoute] = []
    @Published var activeRoute: NavigationRoute?
    @Published var isCalculatingRoute: Bool = false
    @Published var routingErrorMessage: String?

    // Trạng thái thời gian thực khi đang dẫn đường
    @Published private(set) var currentManeuverIndex: Int = 0
    @Published private(set) var nextManeuver: RouteManeuver?
    @Published private(set) var distanceToNextManeuver: Double = 0
    @Published private(set) var remainingDistanceMeters: Double = 0
    @Published private(set) var remainingDurationSeconds: TimeInterval = 0
    @Published private(set) var etaString: String = "--:--"
    @Published private(set) var isOverspeedWarning: Bool = false

    private let routingService = RoutingService()
    private var locationCancellable: AnyCancellable?
    private var offRouteStrikeCount: Int = 0
    private var lastRerouteDate: Date = .distantPast
    private var announcedStepThresholds: Set<String> = []
    private var tripStartDate: Date?
    private var lastLiveActivityUpdate: Date = .distantPast
    private var lastWatchSyncDate: Date = .distantPast

    private let offRouteThresholdMeters: CLLocationDistance = 45.0
    private let requiredOffRouteStrikes: Int = 3
    private let rerouteCooldownSeconds: TimeInterval = 12.0

    weak var locationManager: LocationManager?
    weak var dataStore: LocalDataStore?
    weak var voiceService: VoiceGuidanceService?
    weak var cameraAlertService: SpeedCameraAlertService?
    weak var watchManager: WatchConnectivityManager?
    weak var liveActivityManager: LiveActivityManager?

    func bind(
        locationManager: LocationManager,
        dataStore: LocalDataStore,
        voiceService: VoiceGuidanceService,
        cameraAlertService: SpeedCameraAlertService,
        watchManager: WatchConnectivityManager,
        liveActivityManager: LiveActivityManager
    ) {
        self.locationManager = locationManager
        self.dataStore = dataStore
        self.voiceService = voiceService
        self.cameraAlertService = cameraAlertService
        self.watchManager = watchManager
        self.liveActivityManager = liveActivityManager

        self.selectedVehicle = dataStore.settings.preferredVehicle
        self.voiceService?.isMuted = !dataStore.settings.voiceEnabled
        self.voiceService?.volume = dataStore.settings.voiceVolume
        self.voiceService?.alertDistanceMeters = dataStore.settings.voiceAlertDistanceMeters

        locationCancellable?.cancel()
        locationCancellable = locationManager.$currentLocation
            .compactMap { $0 }
            .sink { [weak self] location in
                self?.handleLocationUpdate(location)
            }
    }

    // MARK: - Route Calculation & Preview

    func previewRoute(to place: PlaceResult, vehicle: VehicleType? = nil) async {
        guard let origin = locationManager?.currentCoordinate else {
            routingErrorMessage = "Chưa có tín hiệu GPS hiện tại. Vui lòng chờ GPS ổn định hoặc cấp quyền vị trí."
            return
        }

        if let vehicle {
            selectedVehicle = vehicle
            dataStore?.settings.preferredVehicle = vehicle
            dataStore?.saveSettings()
        }

        destination = place
        isCalculatingRoute = true
        routingErrorMessage = nil

        do {
            let settings = dataStore?.settings ?? AppSettings()
            let routes = try await routingService.calculateRoutes(
                from: origin,
                to: place.coordinate.coordinate,
                vehicle: selectedVehicle,
                settings: settings
            )
            candidateRoutes = routes
            activeRoute = routes.first
            phase = .previewing
            if let first = routes.first {
                remainingDistanceMeters = first.distanceMeters
                remainingDurationSeconds = first.durationSeconds
                etaString = NavigationFormatter.formatETA(from: first.durationSeconds)
            }
        } catch {
            routingErrorMessage = error.localizedDescription
            candidateRoutes = []
            activeRoute = nil
        }
        isCalculatingRoute = false
    }

    func selectRoute(id: UUID) {
        guard let found = candidateRoutes.first(where: { $0.id == id }) else { return }
        activeRoute = found
        remainingDistanceMeters = found.distanceMeters
        remainingDurationSeconds = found.durationSeconds
        etaString = NavigationFormatter.formatETA(from: found.durationSeconds)
    }

    // MARK: - Real-time Navigation Controls

    func startNavigation() {
        guard let route = activeRoute else { return }
        phase = .navigating
        tripStartDate = Date()
        currentManeuverIndex = route.maneuvers.count > 1 ? 1 : 0
        nextManeuver = route.maneuvers.indices.contains(currentManeuverIndex) ? route.maneuvers[currentManeuverIndex] : route.maneuvers.first
        remainingDistanceMeters = route.distanceMeters
        remainingDurationSeconds = route.durationSeconds
        etaString = NavigationFormatter.formatETA(from: route.durationSeconds)
        offRouteStrikeCount = 0
        announcedStepThresholds.removeAll()

        // Giữ màn hình không tắt khi đang dẫn đường & bật GPS chạy nền
        UIApplication.shared.isIdleTimerDisabled = true
        let allowBg = dataStore?.settings.backgroundLocationEnabled ?? true
        locationManager?.startUpdatingLocation(enableBackground: allowBg)

        if let first = nextManeuver {
            voiceService?.speak("Bắt đầu dẫn đường bằng \(selectedVehicle.displayName). \(first.instruction)", priority: .high)
        } else {
            voiceService?.speak("Bắt đầu dẫn đường bằng \(selectedVehicle.displayName).", priority: .high)
        }

        syncExternalSurfaces(force: true)
        if let dest = destination {
            liveActivityManager?.startActivity(
                destinationName: dest.name,
                maneuver: nextManeuver,
                distanceToTurn: distanceToNextManeuver,
                remainingDistance: remainingDistanceMeters,
                eta: etaString
            )
        }
    }

    func pauseNavigation() {
        guard phase == .navigating else { return }
        phase = .paused
        voiceService?.stopSpeaking()
        syncExternalSurfaces(force: true)
    }

    func resumeNavigation() {
        guard phase == .paused else { return }
        phase = .navigating
        voiceService?.speak("Tiếp tục dẫn đường.", priority: .normal)
        syncExternalSurfaces(force: true)
    }

    func stopNavigation(completed: Bool = false) {
        if let route = activeRoute, let dest = destination, tripStartDate != nil {
            let item = TripHistoryItem(
                destinationName: dest.name,
                destinationAddress: dest.address,
                destinationCoordinate: dest.coordinate,
                vehicle: route.vehicle,
                distanceMeters: route.distanceMeters,
                durationSeconds: route.durationSeconds,
                startedAt: tripStartDate ?? Date(),
                completed: completed
            )
            dataStore?.addTripHistory(item)
        }

        UIApplication.shared.isIdleTimerDisabled = false
        locationManager?.configureBackgroundUpdates(enabled: false)
        voiceService?.stopSpeaking()
        liveActivityManager?.endActivity()

        phase = .idle
        activeRoute = nil
        candidateRoutes = []
        destination = nil
        nextManeuver = nil
        currentManeuverIndex = 0
        distanceToNextManeuver = 0
        remainingDistanceMeters = 0
        remainingDurationSeconds = 0
        etaString = "--:--"
        tripStartDate = nil
        offRouteStrikeCount = 0
        announcedStepThresholds.removeAll()
        syncExternalSurfaces(force: true)
    }

    // MARK: - Continuous GPS Processing

    private func handleLocationUpdate(_ location: CLLocation) {
        let speed = locationManager?.speedKmh ?? 0
        let settings = dataStore?.settings ?? AppSettings()

        // 1. Luôn kiểm tra cảnh báo tốc độ & Camera phạt nguội (kể cả khi đang mở bản đồ tự do)
        isOverspeedWarning = speed > Double(settings.speedLimitWarningKmh) + 3.0

        if let voiceService, let dataStore {
            if let triggered = cameraAlertService?.evaluate(
                location: location,
                speedKmh: speed,
                cameras: dataStore.speedCameras,
                isEnabled: settings.speedCameraAlertEnabled,
                defaultRadiusMeters: settings.speedCameraAlertRadiusMeters,
                voiceService: voiceService
            ) {
                // Gửi cảnh báo + rung ngay lập tức sang Apple Watch
                watchManager?.sendSpeedCameraAlert(camera: triggered.0, distanceMeters: triggered.1)
            }
        }

        // 2. Xử lý dẫn đường thời gian thực khi đang ở trạng thái navigating
        guard phase == .navigating, let route = activeRoute else { return }
        guard let locationManager, locationManager.isReliableForNavigation(location) else { return }

        let userCoord = location.coordinate

        // Kiểm tra đã đến đích (<= 30m)
        if let dest = destination, userCoord.distance(to: dest.coordinate.coordinate) <= 30.0 {
            phase = .arrived
            voiceService?.announceArrival()
            watchManager?.sendArrivalAlert(destinationName: dest.name)
            liveActivityManager?.endActivity()
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
                if self?.phase == .arrived {
                    self?.stopNavigation(completed: true)
                }
            }
            return
        }

        // Cập nhật bước chỉ dẫn tiếp theo
        updateManeuverProgress(userCoord: userCoord, route: route, speedKmh: speed)

        // Kiểm tra đi sai tuyến (off-route) có lọc nhiễu 3 lần liên tiếp
        let distFromRoute = PolylineDecoder.minimumDistance(from: userCoord, to: route.clCoordinates)
        if distFromRoute > offRouteThresholdMeters {
            offRouteStrikeCount += 1
            if offRouteStrikeCount >= requiredOffRouteStrikes &&
                Date().timeIntervalSince(lastRerouteDate) >= rerouteCooldownSeconds {
                offRouteStrikeCount = 0
                lastRerouteDate = Date()
                Task { await triggerAutoReroute(from: userCoord) }
            }
        } else {
            offRouteStrikeCount = 0
        }

        syncExternalSurfaces(force: false)
    }

    private func updateManeuverProgress(userCoord: CLLocationCoordinate2D, route: NavigationRoute, speedKmh: Double) {
        guard !route.maneuvers.isEmpty else { return }

        // Tiến sang bước tiếp theo nếu đã vượt qua điểm rẽ hiện tại (<= 25m)
        while currentManeuverIndex < route.maneuvers.count - 1 {
            let stepLoc = route.maneuvers[currentManeuverIndex].location.coordinate
            if userCoord.distance(to: stepLoc) <= 25.0 {
                currentManeuverIndex += 1
            } else {
                break
            }
        }

        let currentStep = route.maneuvers[currentManeuverIndex]
        nextManeuver = currentStep
        let distToTurn = userCoord.distance(to: currentStep.location.coordinate)
        distanceToNextManeuver = distToTurn

        // Ước lượng quãng đường và thời gian còn lại theo các bước phía trước
        var remDist = distToTurn
        var remDur = currentStep.durationSeconds
        if currentManeuverIndex + 1 < route.maneuvers.count {
            for idx in (currentManeuverIndex + 1)..<route.maneuvers.count {
                remDist += route.maneuvers[idx].distanceMeters
                remDur += route.maneuvers[idx].durationSeconds
            }
        }
        remainingDistanceMeters = remDist
        if speedKmh > 10 {
            let dynamicEtaSec = remDist / (speedKmh / 3.6)
            remainingDurationSeconds = (remDur * 0.65) + (dynamicEtaSec * 0.35)
        } else {
            remainingDurationSeconds = remDur
        }
        etaString = NavigationFormatter.formatETA(from: remainingDurationSeconds)

        // Phát giọng nói theo các mốc khoảng cách (500m, mốc tùy chỉnh của người dùng, 100m, 40m)
        let customDist = dataStore?.settings.voiceAlertDistanceMeters ?? 200.0
        let thresholds: [Double] = Array(Set([500.0, customDist, 100.0, 40.0])).sorted(by: >)
        for threshold in thresholds {
            if distToTurn <= threshold && distToTurn > threshold - 35 {
                let key = "\(currentStep.id.uuidString)-\(Int(threshold))"
                if !announcedStepThresholds.contains(key) {
                    announcedStepThresholds.insert(key)
                    voiceService?.announceManeuver(currentStep, distanceMeters: distToTurn)
                    if threshold <= 100 {
                        watchManager?.sendTurnHapticHint(maneuver: currentStep, distanceMeters: distToTurn)
                    }
                }
                break
            }
        }
    }

    private func triggerAutoReroute(from currentCoord: CLLocationCoordinate2D) async {
        guard let dest = destination else { return }
        phase = .rerouting
        voiceService?.announceRerouting()

        do {
            let settings = dataStore?.settings ?? AppSettings()
            let newRoutes = try await routingService.calculateRoutes(
                from: currentCoord,
                to: dest.coordinate.coordinate,
                vehicle: selectedVehicle,
                settings: settings
            )
            if let best = newRoutes.first {
                candidateRoutes = newRoutes
                activeRoute = best
                currentManeuverIndex = best.maneuvers.count > 1 ? 1 : 0
                nextManeuver = best.maneuvers.indices.contains(currentManeuverIndex) ? best.maneuvers[currentManeuverIndex] : best.maneuvers.first
                announcedStepThresholds.removeAll()
            }
            phase = .navigating
            syncExternalSurfaces(force: true)
        } catch {
            // Giữ trạng thái navigating với tuyến hiện tại nếu tạm thời mất mạng khi tính lại tuyến
            phase = .navigating
        }
    }

    private func syncExternalSurfaces(force: Bool) {
        let now = Date()
        if force || now.timeIntervalSince(lastWatchSyncDate) >= 2.0 {
            lastWatchSyncDate = now
            watchManager?.sendNavigationState(
                phase: phase,
                maneuver: nextManeuver,
                distanceToTurn: distanceToNextManeuver,
                remainingDistance: remainingDistanceMeters,
                eta: etaString,
                speedKmh: locationManager?.speedKmh ?? 0,
                activeCamera: cameraAlertService?.activeAlert
            )
        }

        if force || now.timeIntervalSince(lastLiveActivityUpdate) >= 5.0 {
            lastLiveActivityUpdate = now
            if phase == .navigating || phase == .rerouting || phase == .paused {
                liveActivityManager?.updateActivity(
                    maneuver: nextManeuver,
                    distanceToTurn: distanceToNextManeuver,
                    remainingDistance: remainingDistanceMeters,
                    eta: etaString,
                    isRerouting: phase == .rerouting,
                    activeCameraName: cameraAlertService?.activeAlert?.camera.name
                )
            }
        }
    }
}
