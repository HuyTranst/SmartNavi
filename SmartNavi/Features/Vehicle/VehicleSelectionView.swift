import SwiftUI

/// Màn hình chọn phương tiện di chuyển (ưu tiên Xe máy tại Việt Nam).
struct VehicleSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedVehicle: VehicleType
    var onConfirm: ((VehicleType) -> Void)?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(VehicleType.allCases) { vehicle in
                        Button {
                            selectedVehicle = vehicle
                            onConfirm?(vehicle)
                            dismiss()
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: vehicle.systemImage)
                                    .font(.title2)
                                    .foregroundColor(.white)
                                    .frame(width: 48, height: 48)
                                    .background(selectedVehicle == vehicle ? AppTheme.primaryBlue : Color.gray.opacity(0.45))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(vehicle.displayName)
                                            .font(.headline)
                                            .foregroundColor(AppTheme.textPrimary)
                                        if vehicle == .motorbike {
                                            Text("Ưu tiên VN")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 2)
                                                .background(AppTheme.primaryBlue.opacity(0.18))
                                                .foregroundColor(AppTheme.primaryBlue)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(vehicle.descriptionText)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                if selectedVehicle == vehicle {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundColor(AppTheme.primaryBlue)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }
                } header: {
                    Text("Chọn phương tiện định tuyến")
                } footer: {
                    Text("SMART NAVI sử dụng Valhalla OpenStreetMap (costing: motorcycle) để tính tuyến đường dành riêng cho xe máy tại Việt Nam, tránh đường cao tốc cấm xe máy.")
                }
            }
            .navigationTitle("Chọn phương tiện")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
