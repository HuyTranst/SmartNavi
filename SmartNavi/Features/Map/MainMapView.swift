import SwiftUI
import CoreLocation

/// Màn hình chính ưu tiên bản đồ GPS toàn màn hình, lấy cảm hứng từ G Navigation.
struct MainMapView: View {
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var mapService: MapService
    @ObservedObject var dataStore: LocalDataStore
    @ObservedObject var navigationManager: NavigationManager
    @ObservedObject var voiceService: VoiceGuidanceService
    @ObservedObject var cameraAlertService: SpeedCameraAlertService
    @ObservedObject var watchManager: WatchConnectivityManager
    @ObservedObject var liveActivityManager: LiveActivityManager
    @ObservedObject var offlineMapManager: OfflineMapManager
    @ObservedObject var trafficService: TrafficService
    @ObservedObject var networkMonitor: NetworkMonitor

    enum ActiveSheet: Identifiable {
        case search
        case vehicle
        case favorites
        case history
        case speedCameras(CLLocationCoordinate2D?)
        case watch
        case offlineMaps
        case traffic
        case settings

        var id: String {
            switch self {
            case .search: return "search"
            case .vehicle: return "vehicle"
            case .favorites: return "favorites"
            case .history: return "history"
            case .speedCameras: return "speedCameras"
            case .watch: return "watch"
            case .offlineMaps: return "offlineMaps"
            case .traffic: return "traffic"
            case .settings: return "settings"
            }
        }
    }

    @State private var activeSheet: ActiveSheet?
    @State private var longPressedCoordinate: CLLocationCoordinate2D?
    @State private var showLongPressMenu: Bool = false

    private var isNavigatingMode: Bool {
        navigationManager.phase == .navigating ||
        navigationManager.phase == .paused ||
        navigationManager.phase == .rerouting
    }

    var body: some View {
        ZStack {
            // 1. Bản đồ GPS thực tế toàn màn hình
            SmartMapView(
                mapService: mapService,
                userLocation: locationManager.currentLocation,
                userCourse: locationManager.course,
                navigationPhase: navigationManager.phase,
                routes: navigationManager.candidateRoutes,
                selectedRouteID: navigationManager.activeRoute?.id,
                destination: navigationManager.destination,
                speedCameras: dataStore.speedCameras,
                trafficIncidents: dataStore.trafficIncidents,
                onLongPressCoordinate: { coord in
                    longPressedCoordinate = coord
                    showLongPressMenu = true
                },
                onSelectRoute: { id in
                    navigationManager.selectRoute(id: id)
                }
            )
            .ignoresSafeArea()

            // 2. Lớp giao diện nổi (HUD)
            VStack(spacing: 10) {
                // Thanh trạng thái mạng / GPS lỗi nếu có
                if !networkMonitor.isConnected || locationManager.isGPSLost || locationManager.lastErrorMessage != nil {
                    statusWarningBanner
                        .padding(.horizontal, 14)
                }

                // Cảnh báo Camera Phạt Nguội (hiện đỏ nổi bật khi cách <= 200m)
                if let alert = cameraAlertService.activeAlert {
                    speedCameraAlertBanner(alert)
                        .padding(.horizontal, 14)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // HUD dẫn đường hoặc Thanh tìm kiếm chính
                if isNavigatingMode {
                    ActiveNavigationTopBanner(navigationManager: navigationManager)
                        .padding(.horizontal, 14)
                } else {
                    topSearchHeader
                        .padding(.horizontal, 14)
                }

                Spacer()

                // Các nút điều khiển bên phải bản đồ (2D/3D, Phóng to/Thu nhỏ, Định vị lại, Ghim Camera, Sự cố)
                HStack(alignment: .bottom) {
                    // Đồng hồ tốc độ nổi khi không ở chế độ dẫn đường
                    if !isNavigatingMode {
                        speedAndStreetPill
                    }

                    Spacer()

                    mapRightControlStack
                }
                .padding(.horizontal, 14)

                // Khu vực dưới cùng theo trạng thái (Dẫn đường / Xem trước tuyến / Thanh công cụ chính)
                if isNavigatingMode {
                    ActiveNavigationBottomBar(
                        navigationManager: navigationManager,
                        voiceService: voiceService,
                        currentSpeedKmh: locationManager.speedKmh
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                } else if navigationManager.phase == .previewing {
                    RoutePreviewSheet(
                        navigationManager: navigationManager,
                        onChangeVehicle: { newVehicle in
                            if let dest = navigationManager.destination {
                                Task { await navigationManager.previewRoute(to: dest, vehicle: newVehicle) }
                            }
                        },
                        onClose: {
                            navigationManager.stopNavigation(completed: false)
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                } else {
                    bottomNavigationDock
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                }
            }
            .padding(.top, 6)
        }
        .animation(.easeInOut(duration: 0.25), value: cameraAlertService.activeAlert?.id)
        .animation(.easeInOut(duration: 0.25), value: navigationManager.phase)
        .confirmationDialog("Vị trí đã chọn trên bản đồ", isPresented: $showLongPressMenu, titleVisibility: .visible) {
            Button("Dẫn đường tới điểm này") {
                if let coord = longPressedCoordinate {
                    let place = PlaceResult(
                        name: String(format: "Điểm ghim (%.4f, %.4f)", coord.latitude, coord.longitude),
                        address: "Vị trí chọn trực tiếp trên bản đồ",
                        coordinate: GeoPoint(coord)
                    )
                    Task { await navigationManager.previewRoute(to: place) }
                }
            }
            Button("Ghim Camera Phạt Nguội tại đây (báo trước 200m)") {
                activeSheet = .speedCameras(longPressedCoordinate)
            }
            Button("Lưu vào Địa điểm yêu thích") {
                if let coord = longPressedCoordinate {
                    dataStore.addFavorite(
                        FavoritePlace(
                            name: String(format: "Điểm ghim %.4f, %.4f", coord.latitude, coord.longitude),
                            address: "Đã lưu từ bản đồ",
                            coordinate: GeoPoint(coord)
                        )
                    )
                }
            }
            Button("Hủy", role: .cancel) {}
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .search:
                SearchView(
                    dataStore: dataStore,
                    currentCoordinate: locationManager.currentCoordinate
                ) { place in
                    Task { await navigationManager.previewRoute(to: place) }
                }
            case .vehicle:
                VehicleSelectionView(selectedVehicle: $navigationManager.selectedVehicle) { vehicle in
                    dataStore.settings.preferredVehicle = vehicle
                    dataStore.saveSettings()
                }
            case .favorites:
                FavoritesView(dataStore: dataStore) { place in
                    Task { await navigationManager.previewRoute(to: place) }
                }
            case .history:
                TripHistoryView(dataStore: dataStore) { place in
                    Task { await navigationManager.previewRoute(to: place) }
                }
            case .speedCameras(let coord):
                SpeedCameraManagementView(
                    dataStore: dataStore,
                    currentCoordinate: locationManager.currentCoordinate,
                    currentStreetName: locationManager.currentStreetName,
                    prefilledCoordinate: coord
                )
            case .watch:
                WatchConnectionView(watchManager: watchManager)
            case .offlineMaps:
                OfflineMapsView(offlineManager: offlineMapManager)
            case .traffic:
                TrafficReportView(
                    dataStore: dataStore,
                    trafficService: trafficService,
                    currentCoordinate: locationManager.currentCoordinate
                )
            case .settings:
                SettingsView(
                    dataStore: dataStore,
                    mapService: mapService,
                    voiceService: voiceService,
                    locationManager: locationManager,
                    liveActivityManager: liveActivityManager
                )
            }
        }
    }

    // MARK: - Subviews

    private var topSearchHeader: some View {
        HStack(spacing: 10) {
            Button {
                activeSheet = .search
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.headline)
                        .foregroundColor(AppTheme.primaryBlue)
                    Text("Bạn muốn đi đâu?")
                        .font(.body.weight(.medium))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .floatingCard(cornerRadius: 18)
            }

            Button {
                activeSheet = .vehicle
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: navigationManager.selectedVehicle.systemImage)
                        .font(.headline)
                    Text(navigationManager.selectedVehicle.displayName)
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(width: 62, height: 52)
                .background(AppTheme.primaryBlue)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: AppTheme.primaryBlue.opacity(0.35), radius: 8, x: 0, y: 4)
            }
        }
    }

    private func speedCameraAlertBanner(_ alert: ActiveSpeedCameraAlert) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "camera.metering.center.weighted")
                .font(.title2.bold())
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.22))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("CẢNH BÁO CAMERA PHẠT NGUỘI")
                    .font(.caption.bold())
                    .foregroundColor(.yellow)
                Text(alert.camera.name)
                    .font(.headline.bold())
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(alert.distanceMeters.rounded())) m")
                    .font(.title3.bold())
                    .foregroundColor(.white)
                if let limit = alert.camera.speedLimitKmh {
                    Text("Tối đa \(limit) km/h")
                        .font(.caption2.bold())
                        .foregroundColor(.yellow)
                }
            }
        }
        .padding(14)
        .background(AppTheme.dangerRed)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: AppTheme.dangerRed.opacity(0.45), radius: 12, x: 0, y: 5)
    }

    private var statusWarningBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: !networkMonitor.isConnected ? "wifi.slash" : "location.slash.fill")
                .foregroundColor(.white)
            Text(
                locationManager.lastErrorMessage
                    ?? (!networkMonitor.isConnected
                        ? "Không có Internet — đang dùng bản đồ Offline đã tải"
                        : "Tín hiệu GPS yếu hoặc bị gián đoạn...")
            )
            .font(.caption.bold())
            .foregroundColor(.white)
            .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppTheme.warningAmber)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var speedAndStreetPill: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(Int(locationManager.speedKmh.rounded()))")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(navigationManager.isOverspeedWarning ? AppTheme.dangerRed : AppTheme.textPrimary)
                Text("km/h")
                    .font(.caption2.bold())
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .floatingCard(cornerRadius: 14)

            if !locationManager.currentStreetName.isEmpty {
                Text(locationManager.currentStreetName)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .floatingCard(cornerRadius: 12)
                    .frame(maxWidth: 210, alignment: .leading)
            }
        }
    }

    private var mapRightControlStack: some View {
        VStack(spacing: 10) {
            // Chuyển đổi 2D / 3D
            circleControlButton(
                title: mapService.is3DMode ? "3D" : "2D",
                systemImage: nil,
                tint: AppTheme.primaryBlue
            ) {
                mapService.toggle3DMode()
                dataStore.settings.is3DModeEnabled = mapService.is3DMode
                dataStore.saveSettings()
            }

            // Phóng to / Thu nhỏ
            circleControlButton(title: nil, systemImage: "plus", tint: AppTheme.textPrimary) {
                mapService.zoomIn()
            }
            circleControlButton(title: nil, systemImage: "minus", tint: AppTheme.textPrimary) {
                mapService.zoomOut()
            }

            // Nút ghim nhanh Camera phạt nguội tại vị trí GPS hiện tại
            circleControlButton(title: nil, systemImage: "camera.metering.center.weighted", tint: AppTheme.dangerRed) {
                activeSheet = .speedCameras(nil)
            }

            // Nút báo cáo sự cố giao thông
            circleControlButton(title: nil, systemImage: "exclamationmark.triangle.fill", tint: AppTheme.warningAmber) {
                activeSheet = .traffic
            }

            // Nút định vị lại GPS hiện tại
            circleControlButton(
                title: nil,
                systemImage: mapService.isFollowingUser ? "location.fill" : "location",
                tint: AppTheme.primaryBlue
            ) {
                mapService.recenter()
            }
        }
    }

    private func circleControlButton(title: String?, systemImage: String?, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let title {
                    Text(title)
                        .font(.caption.bold())
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.headline)
                }
            }
            .foregroundColor(tint)
            .frame(width: 46, height: 46)
            .floatingCard(cornerRadius: 23)
        }
    }

    private var bottomNavigationDock: some View {
        HStack(spacing: 0) {
            dockItem(title: "Yêu thích", icon: "star.fill", color: .yellow) { activeSheet = .favorites }
            dockItem(title: "Lịch sử", icon: "clock.fill", color: AppTheme.primaryBlue) { activeSheet = .history }
            dockItem(title: "Camera", icon: "camera.metering.center.weighted", color: AppTheme.dangerRed) { activeSheet = .speedCameras(nil) }
            dockItem(title: "Offline", icon: "map.fill", color: AppTheme.successGreen) { activeSheet = .offlineMaps }
            dockItem(title: "Watch", icon: "applewatch", color: AppTheme.primaryCyan) { activeSheet = .watch }
            dockItem(title: "Cài đặt", icon: "gearshape.fill", color: .gray) { activeSheet = .settings }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .floatingCard(cornerRadius: 22)
    }

    private func dockItem(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
    }
}
