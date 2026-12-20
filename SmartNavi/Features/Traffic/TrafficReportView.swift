import SwiftUI
import CoreLocation

/// Màn hình cảnh báo giao thông và báo cáo sự cố (Ùn tắc, Tai nạn, Đường ngập, Giới hạn tốc độ, Camera).
struct TrafficReportView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    let trafficService: TrafficService
    let currentCoordinate: CLLocationCoordinate2D?

    @State private var selectedType: TrafficIncidentType = .congestion
    @State private var title: String = ""
    @State private var detail: String = ""
    @State private var speedLimit: Int = 50

    var body: some View {
        NavigationStack {
            Form {
                Section("Báo cáo sự cố giao thông tại vị trí hiện tại") {
                    Picker("Loại sự cố", selection: $selectedType) {
                        ForEach(TrafficIncidentType.allCases) { type in
                            Label(type.displayName, systemImage: type.systemImage).tag(type)
                        }
                    }

                    TextField("Tiêu đề ngắn (VD: Ngập sâu 30cm)", text: $title)
                    TextField("Mô tả chi tiết (không bắt buộc)", text: $detail)

                    if selectedType == .speedLimit || selectedType == .speedCamera {
                        Stepper("Giới hạn: \(speedLimit) km/h", value: $speedLimit, in: 20...120, step: 10)
                    }

                    Button {
                        guard let coord = currentCoordinate else { return }
                        trafficService.reportIncident(
                            type: selectedType,
                            title: title,
                            description: detail,
                            coordinate: coord,
                            speedLimitKmh: (selectedType == .speedLimit || selectedType == .speedCamera) ? speedLimit : nil,
                            dataStore: dataStore
                        )
                        if selectedType == .speedCamera {
                            dataStore.addSpeedCamera(
                                SpeedCamera(
                                    name: title.isEmpty ? "Camera giao thông" : title,
                                    coordinate: GeoPoint(coord),
                                    speedLimitKmh: speedLimit,
                                    alertRadiusMeters: dataStore.settings.speedCameraAlertRadiusMeters,
                                    note: detail
                                )
                            )
                        }
                        title = ""
                        detail = ""
                    } label: {
                        Label("Lưu báo cáo lên bản đồ", systemImage: "exclamationmark.bubble.fill")
                            .font(.headline)
                            .foregroundColor(AppTheme.primaryBlue)
                    }
                    .disabled(currentCoordinate == nil)
                }

                Section("Sự cố đã báo cáo (\(dataStore.trafficIncidents.count))") {
                    if dataStore.trafficIncidents.isEmpty {
                        Text("Chưa có sự cố giao thông nào được lưu.")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(dataStore.trafficIncidents) { item in
                            HStack(spacing: 12) {
                                Image(systemName: item.type.systemImage)
                                    .foregroundColor(AppTheme.warningAmber)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                    Text(item.type.displayName)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                dataStore.removeTrafficIncident(id: dataStore.trafficIncidents[idx].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Cảnh báo giao thông")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
