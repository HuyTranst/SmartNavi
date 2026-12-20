import SwiftUI

/// Màn hình quản lý Bản đồ Offline theo tỉnh/thành phố Việt Nam.
struct OfflineMapsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var offlineManager: OfflineMapManager

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Label("Dung lượng đã lưu trên máy", systemImage: "internaldrive.fill")
                        Spacer()
                        Text(String(format: "%.1f MB", Double(offlineManager.totalCacheSizeBytes) / (1024.0 * 1024.0)))
                            .font(.headline)
                            .foregroundColor(AppTheme.primaryBlue)
                    }

                    if offlineManager.totalCacheSizeBytes > 0 {
                        Button(role: .destructive) {
                            offlineManager.clearAllOfflineMaps()
                        } label: {
                            Label("Xóa toàn bộ bản đồ Offline", systemImage: "trash")
                        }
                    }
                } header: {
                    Text("Bộ nhớ bản đồ Offline")
                } footer: {
                    Text("Phân biệt rõ: Tính năng hiện tại hỗ trợ XEM BẢN ĐỒ OFFLINE (lớp OpenStreetMap lưu trên iPhone). Tìm kiếm địa chỉ và Định tuyến vẫn cần kết nối Internet; kiến trúc đã tách sẵn RoutingProvider để mở rộng định tuyến offline trong phiên bản sau.")
                }

                Section("Tỉnh / Thành phố Việt Nam") {
                    ForEach(offlineManager.regions) { region in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(region.name)
                                        .font(.headline)
                                    if region.isDownloaded {
                                        Text("Đã tải • \(region.formattedSize) (\(region.downloadedTileCount) ô bản đồ)")
                                            .font(.caption)
                                            .foregroundColor(AppTheme.successGreen)
                                    } else {
                                        Text("Zoom \(region.minZoom)–\(region.maxZoom) • OpenStreetMap")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                if offlineManager.downloadingRegionID == region.id {
                                    Button("Hủy") {
                                        offlineManager.cancelDownload()
                                    }
                                    .font(.caption.bold())
                                    .foregroundColor(AppTheme.dangerRed)
                                } else if region.isDownloaded {
                                    Button(role: .destructive) {
                                        offlineManager.deleteRegion(region)
                                    } label: {
                                        Image(systemName: "trash.circle.fill")
                                            .font(.title2)
                                            .foregroundColor(AppTheme.dangerRed)
                                    }
                                    .buttonStyle(.borderless)
                                } else {
                                    Button {
                                        offlineManager.downloadRegion(region)
                                    } label: {
                                        Image(systemName: "arrow.down.circle.fill")
                                            .font(.title2)
                                            .foregroundColor(AppTheme.primaryBlue)
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(offlineManager.downloadingRegionID != nil)
                                }
                            }

                            if offlineManager.downloadingRegionID == region.id {
                                ProgressView(value: offlineManager.downloadProgress)
                                    .tint(AppTheme.primaryBlue)
                                Text("Đang tải \(Int(offlineManager.downloadProgress * 100))%...")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Bản đồ Offline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
