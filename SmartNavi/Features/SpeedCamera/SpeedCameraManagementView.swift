import SwiftUI
import CoreLocation

/// Quản lý Camera Phạt Nguội do người dùng tự định vị & lưu trên máy.
/// Tự động cảnh báo giọng nói + rung iPhone + rung Apple Watch khi xe cách camera <= 200m.
struct SpeedCameraManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    let currentCoordinate: CLLocationCoordinate2D?
    let currentStreetName: String
    var prefilledCoordinate: CLLocationCoordinate2D? = nil

    @State private var cameraName: String = ""
    @State private var speedLimit: Int = 50
    @State private var alertRadius: Double = 200
    @State private var note: String = ""
    @State private var showAddSheet: Bool = false

    private let speedOptions = [40, 50, 60, 70, 80, 90, 100, 120]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        cameraName = currentStreetName.isEmpty || currentStreetName.contains("Đang xác định")
                            ? "Camera phạt nguội #\(dataStore.speedCameras.count + 1)"
                            : "Camera \(currentStreetName)"
                        alertRadius = dataStore.settings.speedCameraAlertRadiusMeters
                        showAddSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(AppTheme.dangerRed)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ghim Camera tại vị trí GPS hiện tại")
                                    .font(.headline)
                                    .foregroundColor(AppTheme.textPrimary)
                                Text(coordinateLabel(prefilledCoordinate ?? currentCoordinate))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .disabled((prefilledCoordinate ?? currentCoordinate) == nil)
                } footer: {
                    Text("Mẹo: Bạn cũng có thể nhấn giữ trực tiếp lên bất kỳ vị trí nào trên bản đồ để ghim Camera phạt nguội. Khi xe đến gần 200m, SMART NAVI sẽ phát giọng nói tiếng Việt, rung iPhone và gửi rung cảnh báo sang Apple Watch.")
                }

                Section("Danh sách Camera đã lưu (\(dataStore.speedCameras.count))") {
                    if dataStore.speedCameras.isEmpty {
                        Text("Chưa có điểm camera phạt nguội nào được lưu.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(dataStore.speedCameras) { cam in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Image(systemName: "camera.metering.center.weighted")
                                        .foregroundColor(AppTheme.dangerRed)
                                    Text(cam.name)
                                        .font(.headline)
                                    Spacer()
                                    if let limit = cam.speedLimitKmh {
                                        Text("\(limit) km/h")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(AppTheme.dangerRed.opacity(0.15))
                                            .foregroundColor(AppTheme.dangerRed)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(String(format: "Tọa độ: %.5f, %.5f • Báo trước %d m", cam.coordinate.latitude, cam.coordinate.longitude, Int(cam.alertRadiusMeters)))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                if !cam.note.isEmpty {
                                    Text(cam.note)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                dataStore.removeSpeedCamera(id: dataStore.speedCameras[idx].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Camera Phạt Nguội")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear {
                if prefilledCoordinate != nil {
                    cameraName = "Camera phạt nguội #\(dataStore.speedCameras.count + 1)"
                    alertRadius = dataStore.settings.speedCameraAlertRadiusMeters
                    showAddSheet = true
                }
            }
            .sheet(isPresented: $showAddSheet) {
                NavigationStack {
                    Form {
                        Section("Thông tin điểm Camera") {
                            TextField("Tên vị trí camera (VD: Ngã tư Hàng Xanh)", text: $cameraName)
                            Picker("Giới hạn tốc độ", selection: $speedLimit) {
                                ForEach(speedOptions, id: \.self) { spd in
                                    Text("\(spd) km/h").tag(spd)
                                }
                            }
                            VStack(alignment: .leading) {
                                Text("Khoảng cách cảnh báo: \(Int(alertRadius)) m")
                                    .font(.subheadline)
                                Slider(value: $alertRadius, in: 100...500, step: 50)
                            }
                            TextField("Ghi chú (hướng đi, làn xe...)", text: $note)
                        }

                        if let coord = prefilledCoordinate ?? currentCoordinate {
                            Section("Tọa độ GPS lưu vào máy") {
                                Text(String(format: "%.6f, %.6f", coord.latitude, coord.longitude))
                                    .font(.footnote.monospaced())
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .navigationTitle("Lưu Camera Phạt Nguội")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Hủy") { showAddSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Lưu") {
                                if let coord = prefilledCoordinate ?? currentCoordinate {
                                    let cam = SpeedCamera(
                                        name: cameraName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                            ? "Camera phạt nguội"
                                            : cameraName,
                                        streetName: currentStreetName,
                                        coordinate: GeoPoint(coord),
                                        speedLimitKmh: speedLimit,
                                        alertRadiusMeters: alertRadius,
                                        note: note
                                    )
                                    dataStore.addSpeedCamera(cam)
                                }
                                showAddSheet = false
                            }
                            .bold()
                        }
                    }
                }
            }
        }
    }

    private func coordinateLabel(_ coord: CLLocationCoordinate2D?) -> String {
        guard let coord else { return "Đang chờ tín hiệu GPS..." }
        return String(format: "GPS: %.5f, %.5f", coord.latitude, coord.longitude)
    }
}
