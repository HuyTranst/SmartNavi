import SwiftUI

@main
struct SmartNaviApp: App {
    @StateObject private var locationManager = LocationManager()
    @StateObject private var mapService = MapService()
    @StateObject private var dataStore = LocalDataStore()
    @StateObject private var navigationManager = NavigationManager()
    @StateObject private var voiceService = VoiceGuidanceService()
    @StateObject private var cameraAlertService = SpeedCameraAlertService()
    @StateObject private var watchManager = WatchConnectivityManager()
    @StateObject private var liveActivityManager = LiveActivityManager()
    @StateObject private var trafficService = TrafficService()
    @StateObject private var networkMonitor = NetworkMonitor()

    @State private var offlineMapManager: OfflineMapManager?
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                if let offlineMapManager {
                    MainMapView(
                        locationManager: locationManager,
                        mapService: mapService,
                        dataStore: dataStore,
                        navigationManager: navigationManager,
                        voiceService: voiceService,
                        cameraAlertService: cameraAlertService,
                        watchManager: watchManager,
                        liveActivityManager: liveActivityManager,
                        offlineMapManager: offlineMapManager,
                        trafficService: trafficService,
                        networkMonitor: networkMonitor
                    )
                }

                if showSplash {
                    SplashScreenView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .preferredColorScheme(resolvedColorScheme)
            .onAppear {
                if offlineMapManager == nil {
                    offlineMapManager = OfflineMapManager(tileCacheURL: mapService.offlineTileCacheURL)
                }
                mapService.mapStyle = dataStore.settings.mapStyle
                mapService.is3DMode = dataStore.settings.is3DModeEnabled

                navigationManager.bind(
                    locationManager: locationManager,
                    dataStore: dataStore,
                    voiceService: voiceService,
                    cameraAlertService: cameraAlertService,
                    watchManager: watchManager,
                    liveActivityManager: liveActivityManager
                )
                locationManager.startUpdatingLocation(enableBackground: false)

                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    withAnimation(.easeOut(duration: 0.35)) {
                        showSplash = false
                    }
                }
            }
        }
    }

    private var resolvedColorScheme: ColorScheme? {
        switch dataStore.settings.darkModePreference {
        case 1: return .dark
        case 2: return .light
        default: return nil
        }
    }
}
