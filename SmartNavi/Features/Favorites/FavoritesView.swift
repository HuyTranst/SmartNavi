import SwiftUI

/// Màn hình quản lý địa điểm yêu thích (Nhà, Cơ quan, địa điểm đã lưu).
struct FavoritesView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    let onSelectPlace: (PlaceResult) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if dataStore.favorites.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "star.slash")
                            .font(.system(size: 46))
                            .foregroundColor(.secondary)
                        Text("Chưa có địa điểm yêu thích")
                            .font(.headline)
                        Text("Tìm kiếm địa điểm và nhấn biểu tượng ngôi sao để lưu lại tại đây.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    List {
                        ForEach(dataStore.favorites) { fav in
                            Button {
                                onSelectPlace(
                                    PlaceResult(
                                        name: fav.name,
                                        address: fav.address,
                                        coordinate: fav.coordinate
                                    )
                                )
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "star.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(.yellow)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(fav.name)
                                            .font(.headline)
                                            .foregroundColor(AppTheme.textPrimary)
                                        Text(fav.address)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                                        .foregroundColor(AppTheme.primaryBlue)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                dataStore.removeFavorite(id: dataStore.favorites[idx].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Địa điểm yêu thích")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
