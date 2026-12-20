import SwiftUI

/// Màn hình quản lý kết nối Apple Watch (WatchConnectivity) & kiểm tra rung cảnh báo.
struct WatchConnectionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var watchManager: WatchConnectivityManager

    var body: some View {
        NavigationStack {
            List {
                Section("Trạng thái WatchConnectivity") {
                    statusRow(title: "Hỗ trợ WatchConnectivity", ok: watchManager.isSupported)
                    statusRow(title: "Đã ghép nối Apple Watch", ok: watchManager.isPaired)
                    statusRow(title: "Đã cài app SMART NAVI trên Watch", ok: watchManager.isWatchAppInstalled)
                    statusRow(title: "Kết nối trực tiếp (Reachable)", ok: watchManager.isReachable)

                    Text(watchManager.statusMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 4)
                }

                Section("Tính năng đồng bộ sang Apple Watch") {
                    Label("Mũi tên hướng rẽ lớn & khoảng cách", systemImage: "arrow.turn.up.right")
                    Label("Tên đường tiếp theo, ETA & tốc độ", systemImage: "speedometer")
                    Label("Rung cảnh báo Camera phạt nguội trước 200m", systemImage: "camera.metering.center.weighted")
                    Label("Đồng bộ nền khi iPhone khóa màn hình", systemImage: "lock.shield")

                    Button {
                        watchManager.sendTestVibration()
                    } label: {
                        Label("Gửi tín hiệu rung thử sang Apple Watch", systemImage: "applewatch.radiowaves.left.and.right")
                            .font(.headline)
                            .foregroundColor(AppTheme.primaryBlue)
                    }
                    .disabled(!watchManager.isPaired)
                }

                Section("Lưu ý quan trọng về TrollStore & Apple Watch") {
                    Text("TrollStore khai thác CoreTrust trên iOS nên chỉ cài đặt trực tiếp ứng dụng lên iPhone. watchOS yêu cầu chữ ký Apple Developer hợp lệ để cài ứng dụng SmartNaviWatch lên Apple Watch. Source code mục tiêu SmartNaviWatch đã được tích hợp đầy đủ trong dự án để bạn build/ký bằng Xcode khi muốn cài lên Apple Watch thật.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Kết nối Apple Watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func statusRow(title: String, ok: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(ok ? AppTheme.successGreen : .secondary)
        }
    }
}
