import SwiftUI

/// Bảng xem trước tuyến đường (tuyến chính, tuyến thay thế, ETA, quãng đường, danh sách bước rẽ và nút BẮT ĐẦU).
struct RoutePreviewSheet: View {
    @ObservedObject var navigationManager: NavigationManager
    let onChangeVehicle: (VehicleType) -> Void
    let onClose: () -> Void

    @State private var showAllSteps = false

    var body: some View {
        VStack(spacing: 12) {
            // Header điểm đến + nút đóng
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(navigationManager.destination?.name ?? "Điểm đến")
                        .font(.headline)
                        .lineLimit(1)
                    if let addr = navigationManager.destination?.address {
                        Text(addr)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
            }

            // Chọn nhanh phương tiện ngay trên màn hình xem trước tuyến
            HStack(spacing: 8) {
                ForEach(VehicleType.allCases) { v in
                    Button {
                        onChangeVehicle(v)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: v.systemImage)
                            Text(v.displayName)
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(navigationManager.selectedVehicle == v ? AppTheme.primaryBlue : AppTheme.surfaceSecondary)
                        .foregroundColor(navigationManager.selectedVehicle == v ? .white : AppTheme.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }

            if navigationManager.isCalculatingRoute {
                ProgressView("Đang tính tuyến đường thực tế tại Việt Nam...")
                    .padding(.vertical, 16)
            } else if let error = navigationManager.routingErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(AppTheme.dangerRed)
                    .padding(.vertical, 8)
            } else if let active = navigationManager.activeRoute {
                // Cảnh báo minh bạch nếu đang dùng dịch vụ dự phòng cho xe máy
                if let warning = active.warningMessage {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(AppTheme.warningAmber)
                        Text(warning)
                            .font(.caption)
                            .foregroundColor(AppTheme.textPrimary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.warningAmber.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // Danh sách tuyến chính & tuyến thay thế
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(navigationManager.candidateRoutes) { route in
                            let isSelected = route.id == active.id
                            Button {
                                navigationManager.selectRoute(id: route.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(NavigationFormatter.formatDuration(route.durationSeconds))
                                        .font(.headline.bold())
                                        .foregroundColor(isSelected ? .white : AppTheme.textPrimary)
                                    Text("\(NavigationFormatter.formatDistance(route.distanceMeters)) • ETA \(NavigationFormatter.formatETA(from: route.durationSeconds))")
                                        .font(.caption)
                                        .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
                                    Text(route.providerName)
                                        .font(.caption2)
                                        .foregroundColor(isSelected ? .white.opacity(0.8) : AppTheme.primaryBlue)
                                }
                                .padding(12)
                                .frame(minWidth: 165, alignment: .leading)
                                .background(isSelected ? AppTheme.primaryBlue : AppTheme.surfaceSecondary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    }
                }

                // Nút xem danh sách bước chỉ đường + Nút BẮT ĐẦU lớn
                HStack(spacing: 12) {
                    Button {
                        showAllSteps = true
                    } label: {
                        Label("Các bước", systemImage: "list.bullet")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 16)
                            .frame(height: 54)
                            .background(AppTheme.surfaceSecondary)
                            .foregroundColor(AppTheme.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    Button {
                        navigationManager.startNavigation()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "location.north.fill")
                            Text("BẮT ĐẦU")
                                .font(.headline.bold())
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(AppTheme.primaryBlue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .floatingCard(cornerRadius: 24)
        .sheet(isPresented: $showAllSteps) {
            NavigationStack {
                List(navigationManager.activeRoute?.maneuvers ?? []) { step in
                    HStack(spacing: 12) {
                        Image(systemName: step.type.symbolName)
                            .font(.title3.bold())
                            .foregroundColor(AppTheme.primaryBlue)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.instruction)
                                .font(.subheadline.weight(.semibold))
                            Text(NavigationFormatter.formatDistance(step.distanceMeters))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .navigationTitle("Chi tiết các bước chỉ đường")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Xong") { showAllSteps = false }
                    }
                }
            }
        }
    }
}
