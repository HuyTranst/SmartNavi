import Foundation
import MapKit

/// Lớp phủ bản đồ OpenStreetMap (OSM) ưu tiên dữ liệu chi tiết tại Việt Nam và tự động đọc bộ nhớ đệm Offline trước.
final class OfflineAwareOSMTileOverlay: MKTileOverlay {
    private let cacheDirectory: URL
    private let session: URLSession

    init(cacheDirectory: URL) {
        self.cacheDirectory = cacheDirectory
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = [
            "User-Agent": "SmartNavi-iOS/1.0 (https://github.com/HuyTranst/SmartNavi)"
        ]
        config.requestCachePolicy = .returnCacheDataElseLoad
        self.session = URLSession(configuration: config)
        super.init(urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
        self.canReplaceMapContent = true
        self.maximumZ = 19
        self.minimumZ = 3
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        let localURL = cacheDirectory
            .appendingPathComponent("\(path.z)", isDirectory: true)
            .appendingPathComponent("\(path.x)", isDirectory: true)
            .appendingPathComponent("\(path.y).png")

        // 1. Ưu tiên đọc tile Offline đã tải trên máy
        if let localData = try? Data(contentsOf: localURL) {
            result(localData, nil)
            return
        }

        // 2. Nếu chưa có offline, tải trực tiếp từ OSM và lưu cache tạm
        let remoteURL = url(forTilePath: path)
        var request = URLRequest(url: remoteURL)
        request.setValue("SmartNavi-iOS/1.0 (https://github.com/HuyTranst/SmartNavi)", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: request) { data, response, error in
            if let http = response as? HTTPURLResponse, http.statusCode == 200, let data {
                result(data, nil)
            } else {
                result(nil, error)
            }
        }.resume()
    }
}

/// Quản lý cấu hình bản đồ và chế độ hiển thị 2D/3D.
@MainActor
final class MapService: ObservableObject {
    @Published var mapStyle: MapLayerStyle = .openStreetMap
    @Published var is3DMode: Bool = true
    @Published var isFollowingUser: Bool = true
    @Published var recenterTrigger: UUID = UUID()
    @Published var zoomDelta: Double = 0 // >0 zoom in, <0 zoom out
    @Published var zoomTrigger: UUID = UUID()

    let offlineTileCacheURL: URL

    init() {
        let docs = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        offlineTileCacheURL = docs.appendingPathComponent("SmartNaviOSMTiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: offlineTileCacheURL, withIntermediateDirectories: true)
    }

    func recenter() {
        isFollowingUser = true
        recenterTrigger = UUID()
    }

    func zoomIn() {
        zoomDelta = 0.55
        zoomTrigger = UUID()
    }

    func zoomOut() {
        zoomDelta = 1.8
        zoomTrigger = UUID()
    }

    func toggle3DMode() {
        is3DMode.toggle()
        recenterTrigger = UUID()
    }
}
