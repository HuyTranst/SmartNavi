import Foundation
import CoreLocation

/// Khu vực tỉnh/thành phố Việt Nam hỗ trợ tải bản đồ Offline (xem bản đồ không cần Internet).
struct OfflineMapRegion: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let minLat: Double
    let maxLat: Double
    let minLon: Double
    let maxLon: Double
    let minZoom: Int
    let maxZoom: Int
    var isDownloaded: Bool = false
    var sizeBytes: Int64 = 0
    var downloadedTileCount: Int = 0
    var lastUpdated: Date?

    var formattedSize: String {
        let mb = Double(sizeBytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

/// Quản lý tải, lưu trữ và xóa bản đồ nền OpenStreetMap Offline theo tỉnh/thành phố Việt Nam.
/// Lưu ý kiến trúc minh bạch:
/// - Đã triển khai: Xem bản đồ nền Offline (tile OSM lưu trên máy).
/// - Chưa triển khai trong bản hiện tại: Tìm kiếm Offline & Định tuyến Offline hoàn toàn (đã tách sẵn giao thức để mở rộng Valhalla/OSRM cục bộ sau này).
@MainActor
final class OfflineMapManager: ObservableObject {
    @Published private(set) var regions: [OfflineMapRegion] = []
    @Published private(set) var downloadingRegionID: String?
    @Published private(set) var downloadProgress: Double = 0
    @Published private(set) var totalCacheSizeBytes: Int64 = 0
    @Published var errorMessage: String?

    private let tileCacheURL: URL
    private let metadataURL: URL
    private var downloadTask: Task<Void, Never>?

    init(tileCacheURL: URL) {
        self.tileCacheURL = tileCacheURL
        self.metadataURL = tileCacheURL.appendingPathComponent("regions_metadata.json")
        loadRegions()
        recalculateTotalDiskUsage()
    }

    static let defaultVietnamRegions: [OfflineMapRegion] = [
        OfflineMapRegion(id: "hcm", name: "TP. Hồ Chí Minh (Trung tâm)", minLat: 10.70, maxLat: 10.85, minLon: 106.60, maxLon: 106.78, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "hanoi", name: "Hà Nội (Nội thành)", minLat: 20.96, maxLat: 21.09, minLon: 105.76, maxLon: 105.90, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "danang", name: "Đà Nẵng", minLat: 15.98, maxLat: 16.12, minLon: 108.12, maxLon: 108.28, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "haiphong", name: "Hải Phòng", minLat: 20.78, maxLat: 20.90, minLon: 106.60, maxLon: 106.76, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "cantho", name: "Cần Thơ", minLat: 9.98, maxLat: 10.10, minLon: 105.70, maxLon: 105.84, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "nhatrang", name: "Nha Trang (Khánh Hòa)", minLat: 12.18, maxLat: 12.32, minLon: 109.12, maxLon: 109.24, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "dalat", name: "Đà Lạt (Lâm Đồng)", minLat: 11.88, maxLat: 12.00, minLon: 108.38, maxLon: 108.50, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "vungtau", name: "Vũng Tàu (BR-VT)", minLat: 10.31, maxLat: 10.44, minLon: 107.04, maxLon: 107.16, minZoom: 11, maxZoom: 14),
        OfflineMapRegion(id: "hue", name: "Huế (Thừa Thiên Huế)", minLat: 16.40, maxLat: 16.52, minLon: 107.52, maxLon: 107.65, minZoom: 11, maxZoom: 14)
    ]

    func loadRegions() {
        if let data = try? Data(contentsOf: metadataURL),
           let saved = try? JSONDecoder().decode([OfflineMapRegion].self, from: data),
           !saved.isEmpty {
            regions = saved
        } else {
            regions = Self.defaultVietnamRegions
        }
    }

    private func saveRegions() {
        if let data = try? JSONEncoder().encode(regions) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    /// Tải toàn bộ tile bản đồ cho một tỉnh/thành phố về bộ nhớ máy.
    func downloadRegion(_ region: OfflineMapRegion) {
        guard downloadingRegionID == nil else { return }
        downloadingRegionID = region.id
        downloadProgress = 0
        errorMessage = nil

        let tiles = enumerateTiles(for: region)
        let cacheURL = self.tileCacheURL

        downloadTask = Task {
            let config = URLSessionConfiguration.default
            config.httpAdditionalHeaders = [
                "User-Agent": "SmartNavi-iOS/1.0 (https://github.com/HuyTranst/SmartNavi)"
            ]
            let session = URLSession(configuration: config)

            var downloadedBytes: Int64 = 0
            var successCount = 0
            let total = max(1, tiles.count)

            for (index, tile) in tiles.enumerated() {
                if Task.isCancelled { break }
                let localDir = cacheURL
                    .appendingPathComponent("\(tile.z)", isDirectory: true)
                    .appendingPathComponent("\(tile.x)", isDirectory: true)
                let localFile = localDir.appendingPathComponent("\(tile.y).png")

                if let existingData = try? Data(contentsOf: localFile) {
                    downloadedBytes += Int64(existingData.count)
                    successCount += 1
                } else {
                    let urlStr = "https://tile.openstreetmap.org/\(tile.z)/\(tile.x)/\(tile.y).png"
                    if let url = URL(string: urlStr) {
                        do {
                            let (data, response) = try await session.data(from: url)
                            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                                try FileManager.default.createDirectory(at: localDir, withIntermediateDirectories: true)
                                try data.write(to: localFile, options: .atomic)
                                downloadedBytes += Int64(data.count)
                                successCount += 1
                            }
                        } catch {
                            // Bỏ qua tile lỗi đơn lẻ, tiếp tục tải
                        }
                    }
                    // Giãn nhịp nhẹ tôn trọng chính sách OSM tile server
                    try? await Task.sleep(nanoseconds: 45_000_000)
                }

                await MainActor.run {
                    self.downloadProgress = Double(index + 1) / Double(total)
                }
            }

            await MainActor.run {
                if let idx = self.regions.firstIndex(where: { $0.id == region.id }) {
                    self.regions[idx].isDownloaded = successCount > 0
                    self.regions[idx].sizeBytes = downloadedBytes
                    self.regions[idx].downloadedTileCount = successCount
                    self.regions[idx].lastUpdated = Date()
                    self.saveRegions()
                }
                self.downloadingRegionID = nil
                self.downloadProgress = 0
                self.recalculateTotalDiskUsage()
            }
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        downloadingRegionID = nil
        downloadProgress = 0
    }

    func deleteRegion(_ region: OfflineMapRegion) {
        let tiles = enumerateTiles(for: region)
        let fm = FileManager.default
        for tile in tiles {
            let file = tileCacheURL
                .appendingPathComponent("\(tile.z)", isDirectory: true)
                .appendingPathComponent("\(tile.x)", isDirectory: true)
                .appendingPathComponent("\(tile.y).png")
            try? fm.removeItem(at: file)
        }
        if let idx = regions.firstIndex(where: { $0.id == region.id }) {
            regions[idx].isDownloaded = false
            regions[idx].sizeBytes = 0
            regions[idx].downloadedTileCount = 0
            regions[idx].lastUpdated = nil
            saveRegions()
        }
        recalculateTotalDiskUsage()
    }

    func clearAllOfflineMaps() {
        cancelDownload()
        let fm = FileManager.default
        if let contents = try? fm.contentsOfDirectory(at: tileCacheURL, includingPropertiesForKeys: nil) {
            for item in contents {
                try? fm.removeItem(at: item)
            }
        }
        regions = Self.defaultVietnamRegions
        saveRegions()
        recalculateTotalDiskUsage()
    }

    func recalculateTotalDiskUsage() {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: tileCacheURL, includingPropertiesForKeys: [.fileSizeKey]) else {
            totalCacheSizeBytes = 0
            return
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                total += Int64(size)
            }
        }
        totalCacheSizeBytes = total
    }

    // MARK: - Slippy Map Tile Math

    private struct TileCoord { let z: Int; let x: Int; let y: Int }

    private func enumerateTiles(for region: OfflineMapRegion) -> [TileCoord] {
        var result: [TileCoord] = []
        for z in region.minZoom...region.maxZoom {
            let xMin = lonToTileX(region.minLon, zoom: z)
            let xMax = lonToTileX(region.maxLon, zoom: z)
            let yMin = latToTileY(region.maxLat, zoom: z)
            let yMax = latToTileY(region.minLat, zoom: z)
            for x in min(xMin, xMax)...max(xMin, xMax) {
                for y in min(yMin, yMax)...max(yMin, yMax) {
                    result.append(TileCoord(z: z, x: x, y: y))
                }
            }
        }
        return result
    }

    private func lonToTileX(_ lon: Double, zoom: Int) -> Int {
        Int(floor((lon + 180.0) / 360.0 * pow(2.0, Double(zoom))))
    }

    private func latToTileY(_ lat: Double, zoom: Int) -> Int {
        let latRad = lat * .pi / 180.0
        let n = pow(2.0, Double(zoom))
        return Int(floor((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0 * n))
    }
}
