import SwiftUI

/// Màn hình lịch sử hành trình đã dẫn đường.
struct TripHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    let onSelectPlace: (PlaceResult) -> Void

    private var dateFormatter: DateFormatter {
        let df = DateFormatter()
        df.dateFormat = "HH:mm dd/MM/yyyy"
        return df
    }

    var body: some View {
        NavigationStack {
            Group {
                if dataStore.tripHistory.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 46))
                            .foregroundColor(.secondary)
                        Text("Chưa có lịch sử hành trình")
                            .font(.headline)
                        Text("Các chuyến đi dẫn đường thực tế của bạn sẽ được lưu tự động trên iPhone.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    List {
                        ForEach(dataStore.tripHistory) { item in
                            Button {
                                onSelectPlace(
                                    PlaceResult(
                                        name: item.destinationName,
                                        address: item.destinationAddress,
                                        coordinate: item.destinationCoordinate
                                    )
                                )
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: item.vehicle.systemImage)
                                        .font(.title3)
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(AppTheme.primaryBlue)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.destinationName)
                                            .font(.headline)
                                            .foregroundColor(AppTheme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(NavigationFormatter.formatDistance(item.distanceMeters)) • \(NavigationFormatter.formatDuration(item.durationSeconds)) • \(item.vehicle.displayName)")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text(dateFormatter.string(from: item.startedAt))
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                dataStore.removeTripHistory(id: dataStore.tripHistory[idx].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Lịch sử hành trình")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
