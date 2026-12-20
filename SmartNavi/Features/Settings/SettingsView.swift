import SwiftUI

/// Màn hình Cài đặt toàn diện của SMART NAVI.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    @ObservedObject var mapService: MapService
    @ObservedObject var voiceService: VoiceGuidanceService
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var liveActivityManager: LiveActivityManager

    @State private var exportedFileURL: URL?
    @State private var showClearConfirm = false
    @State private var exportError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Giao diện & Bản đồ") {
                    Picker("Chế độ màu", selection: $dataStore.settings.darkModePreference) {
                        Text("Theo hệ thống").tag(0)
                        Text("Chế độ tối (Dark)").tag(1)
                        Text("Chế độ sáng (Light)").tag(2)
                    }

                    Picker("Lớp bản đồ", selection: $dataStore.settings.mapStyle) {
                        ForEach(MapLayerStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }

                    Toggle("Chế độ bản đồ 3D nghiêng", isOn: $dataStore.settings.is3DModeEnabled)
                }

                Section("Giọng nói tiếng Việt") {
                    Toggle("Bật giọng nói chỉ đường", isOn: $dataStore.settings.voiceEnabled)

                    VStack(alignment: .leading) {
                        Text("Âm lượng: \(Int(dataStore.settings.voiceVolume * 100))%")
                            .font(.subheadline)
                        Slider(value: $dataStore.settings.voiceVolume, in: 0.1...1.0, step: 0.05)
                    }

                    VStack(alignment: .leading) {
                        Text("Khoảng cách nhắc rẽ: \(Int(dataStore.settings.voiceAlertDistanceMeters)) m")
                            .font(.subheadline)
                        Slider(value: $dataStore.settings.voiceAlertDistanceMeters, in: 100...500, step: 50)
                    }

                    Button {
                        voiceService.isMuted = false
                        voiceService.volume = dataStore.settings.voiceVolume
                        voiceService.speak("Sau 200 mét rẽ phải. Chú ý phía trước có camera phạt nguội.", priority: .high)
                    } label: {
                        Label("Nghe thử giọng nói tiếng Việt", systemImage: "speaker.wave.3.fill")
                    }
                }

                Section("Cảnh báo Camera Phạt Nguội & Tốc độ") {
                    Toggle("Bật cảnh báo Camera phạt nguội", isOn: $dataStore.settings.speedCameraAlertEnabled)

                    VStack(alignment: .leading) {
                        Text("Bán kính cảnh báo mặc định: \(Int(dataStore.settings.speedCameraAlertRadiusMeters)) m")
                            .font(.subheadline)
                        Slider(value: $dataStore.settings.speedCameraAlertRadiusMeters, in: 100...500, step: 50)
                    }

                    Stepper(
                        "Cảnh báo quá tốc độ: \(dataStore.settings.speedLimitWarningKmh) km/h",
                        value: $dataStore.settings.speedLimitWarningKmh,
                        in: 30...120,
                        step: 5
                    )
                }

                Section("GPS nền khi khóa màn hình") {
                    Toggle("Duy trì GPS khi khóa màn hình", isOn: $dataStore.settings.backgroundLocationEnabled)

                    Button {
                        locationManager.requestAlwaysAuthorization()
                    } label: {
                        Label("Cấp quyền Vị trí Luôn luôn (Always)", systemImage: "location.fill")
                    }

                    HStack {
                        Text("Trạng thái Live Activity")
                        Spacer()
                        Text(liveActivityManager.statusNote)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section {
                    TextField("URL máy chủ Valhalla tùy chỉnh (để trống dùng mặc định)", text: $dataStore.settings.customValhallaURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    SecureField("GraphHopper API Key (tùy chọn)", text: $dataStore.settings.graphHopperAPIKey)
                } header: {
                    Text("Dịch vụ định tuyến nâng cao (Không lưu khóa trong mã nguồn)")
                } footer: {
                    Text("Mặc định sử dụng Valhalla OpenStreetMap miễn phí có hỗ trợ xe máy tại Việt Nam. API Key bạn nhập chỉ được lưu cục bộ trên iPhone.")
                }

                Section("Dữ liệu cá nhân") {
                    Button {
                        do {
                            exportedFileURL = try dataStore.exportAllDataToFile()
                            exportError = nil
                        } catch {
                            exportError = error.localizedDescription
                        }
                    } label: {
                        Label("Tạo bản sao lưu dữ liệu (JSON)", systemImage: "square.and.arrow.up")
                    }

                    if let url = exportedFileURL {
                        ShareLink(item: url) {
                            Label("Chia sẻ / Lưu file sao lưu JSON", systemImage: "doc.badge.arrow.up")
                                .foregroundColor(AppTheme.successGreen)
                        }
                    }

                    if let exportError {
                        Text(exportError)
                            .font(.caption)
                            .foregroundColor(AppTheme.dangerRed)
                    }

                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("Xóa toàn bộ dữ liệu cá nhân", systemImage: "trash.fill")
                    }
                }

                Section("Thông tin ứng dụng") {
                    HStack {
                        Text("Ứng dụng")
                        Spacer()
                        Text("SMART NAVI iOS")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Build")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        applyAndSave()
                        dismiss()
                    }
                    .bold()
                }
            }
            .onDisappear {
                applyAndSave()
            }
            .alert("Xóa toàn bộ dữ liệu?", isPresented: $showClearConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    dataStore.clearAllUserData()
                }
            } message: {
                Text("Thao tác này sẽ xóa toàn bộ địa điểm yêu thích, lịch sử hành trình, lịch sử tìm kiếm, camera phạt nguội và báo cáo sự cố đã lưu trên máy.")
            }
        }
    }

    private func applyAndSave() {
        mapService.mapStyle = dataStore.settings.mapStyle
        mapService.is3DMode = dataStore.settings.is3DModeEnabled
        voiceService.isMuted = !dataStore.settings.voiceEnabled
        voiceService.volume = dataStore.settings.voiceVolume
        voiceService.alertDistanceMeters = dataStore.settings.voiceAlertDistanceMeters
        dataStore.saveSettings()
    }
}
