import Foundation
import Combine

/// Kho lưu trữ cục bộ an toàn trên iPhone (Favorites, Lịch sử hành trình, Camera phạt nguội, Sự cố giao thông, Cài đặt).
/// Tương thích từ iOS 16.0 trở lên, hỗ trợ App Group để chia sẻ dữ liệu với Widget & Live Activity.
@MainActor
final class LocalDataStore: ObservableObject {
    static let appGroupID = "group.com.huytranst.smartnavi"

    @Published var favorites: [FavoritePlace] = []
    @Published var tripHistory: [TripHistoryItem] = []
    @Published var searchHistory: [String] = []
    @Published var speedCameras: [SpeedCamera] = []
    @Published var trafficIncidents: [TrafficIncident] = []
    @Published var settings: AppSettings = AppSettings()

    private let baseURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        let fm = FileManager.default
        if let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) {
            baseURL = groupURL.appendingPathComponent("SmartNaviData", isDirectory: true)
        } else {
            let docs = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            baseURL = docs.appendingPathComponent("SmartNaviData", isDirectory: true)
        }
        try? fm.createDirectory(at: baseURL, withIntermediateDirectories: true)

        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        loadAll()
    }

    // MARK: - Load & Save

    func loadAll() {
        favorites = load(fileName: "favorites.json") ?? []
        tripHistory = load(fileName: "trip_history.json") ?? []
        searchHistory = load(fileName: "search_history.json") ?? []
        speedCameras = load(fileName: "speed_cameras.json") ?? []
        trafficIncidents = load(fileName: "traffic_incidents.json") ?? []
        settings = load(fileName: "settings.json") ?? AppSettings()
    }

    private func load<T: Decodable>(fileName: String) -> T? {
        let url = baseURL.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func save<T: Encodable>(_ value: T, fileName: String) {
        let url = baseURL.appendingPathComponent(fileName)
        if let data = try? encoder.encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }

    // MARK: - Favorites

    func addFavorite(_ place: FavoritePlace) {
        if !favorites.contains(where: { $0.id == place.id }) {
            favorites.insert(place, at: 0)
            save(favorites, fileName: "favorites.json")
        }
    }

    func removeFavorite(id: UUID) {
        favorites.removeAll { $0.id == id }
        save(favorites, fileName: "favorites.json")
    }

    // MARK: - Trip History

    func addTripHistory(_ item: TripHistoryItem) {
        tripHistory.insert(item, at: 0)
        if tripHistory.count > 100 {
            tripHistory = Array(tripHistory.prefix(100))
        }
        save(tripHistory, fileName: "trip_history.json")
    }

    func removeTripHistory(id: UUID) {
        tripHistory.removeAll { $0.id == id }
        save(tripHistory, fileName: "trip_history.json")
    }

    // MARK: - Search History

    func addSearchQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        searchHistory.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        searchHistory.insert(trimmed, at: 0)
        if searchHistory.count > 30 {
            searchHistory = Array(searchHistory.prefix(30))
        }
        save(searchHistory, fileName: "search_history.json")
    }

    func clearSearchHistory() {
        searchHistory = []
        save(searchHistory, fileName: "search_history.json")
    }

    // MARK: - Speed Cameras (Camera phạt nguội người dùng tự lưu)

    func addSpeedCamera(_ camera: SpeedCamera) {
        speedCameras.insert(camera, at: 0)
        save(speedCameras, fileName: "speed_cameras.json")
    }

    func updateSpeedCamera(_ camera: SpeedCamera) {
        if let idx = speedCameras.firstIndex(where: { $0.id == camera.id }) {
            speedCameras[idx] = camera
            save(speedCameras, fileName: "speed_cameras.json")
        }
    }

    func removeSpeedCamera(id: UUID) {
        speedCameras.removeAll { $0.id == id }
        save(speedCameras, fileName: "speed_cameras.json")
    }

    // MARK: - Traffic Incidents

    func addTrafficIncident(_ incident: TrafficIncident) {
        trafficIncidents.insert(incident, at: 0)
        if trafficIncidents.count > 200 {
            trafficIncidents = Array(trafficIncidents.prefix(200))
        }
        save(trafficIncidents, fileName: "traffic_incidents.json")
    }

    func removeTrafficIncident(id: UUID) {
        trafficIncidents.removeAll { $0.id == id }
        save(trafficIncidents, fileName: "traffic_incidents.json")
    }

    // MARK: - Settings

    func saveSettings() {
        save(settings, fileName: "settings.json")
    }

    // MARK: - Export & Clear

    struct ExportBundle: Codable {
        let exportedAt: Date
        let favorites: [FavoritePlace]
        let tripHistory: [TripHistoryItem]
        let speedCameras: [SpeedCamera]
        let trafficIncidents: [TrafficIncident]
        let settings: AppSettings
    }

    /// Xuất toàn bộ dữ liệu cá nhân ra file JSON để sao lưu hoặc chia sẻ.
    func exportAllDataToFile() throws -> URL {
        let bundle = ExportBundle(
            exportedAt: Date(),
            favorites: favorites,
            tripHistory: tripHistory,
            speedCameras: speedCameras,
            trafficIncidents: trafficIncidents,
            settings: settings
        )
        let data = try encoder.encode(bundle)
        let exportURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("SmartNavi-Backup-\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: exportURL, options: .atomic)
        return exportURL
    }

    /// Xóa toàn bộ dữ liệu người dùng.
    func clearAllUserData() {
        favorites = []
        tripHistory = []
        searchHistory = []
        speedCameras = []
        trafficIncidents = []
        save(favorites, fileName: "favorites.json")
        save(tripHistory, fileName: "trip_history.json")
        save(searchHistory, fileName: "search_history.json")
        save(speedCameras, fileName: "speed_cameras.json")
        save(trafficIncidents, fileName: "traffic_incidents.json")
    }
}
