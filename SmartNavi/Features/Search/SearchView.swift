import SwiftUI
import CoreLocation

/// Màn hình tìm kiếm địa điểm, địa chỉ, tên đường, tọa độ và 9 danh mục POI xung quanh.
struct SearchView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var dataStore: LocalDataStore
    let currentCoordinate: CLLocationCoordinate2D?
    let onSelectPlace: (PlaceResult) -> Void

    @State private var query: String = ""
    @State private var results: [PlaceResult] = []
    @State private var isSearching: Bool = false
    @State private var errorText: String?
    @State private var selectedCategory: POICategory?

    private let searchService = SearchService()

    private let columns = [
        GridItem(.adaptive(minimum: 105), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Ô nhập tìm kiếm lớn dễ thao tác
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(AppTheme.primaryBlue)
                    TextField("Tìm địa chỉ, tên đường, tọa độ (10.77, 106.70)...", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit {
                            Task { await performSearch() }
                        }
                    if !query.isEmpty {
                        Button {
                            query = ""
                            results = []
                            selectedCategory = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(14)
                .background(AppTheme.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal)
                .padding(.top, 8)

                if isSearching {
                    ProgressView("Đang tìm kiếm địa điểm thực tế...")
                        .padding(.top, 28)
                    Spacer()
                } else if !results.isEmpty {
                    List(results) { place in
                        HStack(spacing: 12) {
                            Image(systemName: place.category?.systemImage ?? "mappin.circle.fill")
                                .font(.title2)
                                .foregroundColor(AppTheme.primaryBlue)
                                .frame(width: 34)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(place.name)
                                    .font(.headline)
                                    .lineLimit(1)
                                Text(place.address)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                                if let dist = place.distanceMeters {
                                    Text("Cách vị trí hiện tại \(NavigationFormatter.formatDistance(dist))")
                                        .font(.caption2.bold())
                                        .foregroundColor(AppTheme.primaryBlue)
                                }
                            }

                            Spacer()

                            Button {
                                dataStore.addFavorite(
                                    FavoritePlace(
                                        name: place.name,
                                        address: place.address,
                                        coordinate: place.coordinate
                                    )
                                )
                            } label: {
                                Image(systemName: "star")
                                    .foregroundColor(.orange)
                            }
                            .buttonStyle(.borderless)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            dataStore.addSearchQuery(place.name)
                            onSelectPlace(place)
                            dismiss()
                        }
                    }
                    .listStyle(.plain)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if let errorText {
                                Text(errorText)
                                    .font(.footnote)
                                    .foregroundColor(AppTheme.dangerRed)
                                    .padding(.horizontal)
                            }

                            // 9 danh mục địa điểm xung quanh
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Địa điểm xung quanh")
                                    .font(.headline)
                                    .padding(.horizontal)

                                LazyVGrid(columns: columns, spacing: 10) {
                                    ForEach(POICategory.allCases) { category in
                                        Button {
                                            selectedCategory = category
                                            Task { await searchCategory(category) }
                                        } label: {
                                            VStack(spacing: 8) {
                                                Image(systemName: category.systemImage)
                                                    .font(.title3)
                                                    .foregroundColor(AppTheme.primaryBlue)
                                                Text(category.displayName)
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundColor(AppTheme.textPrimary)
                                                    .lineLimit(1)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 12)
                                            .background(AppTheme.surfaceSecondary)
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }

                            // Địa điểm yêu thích nhanh
                            if !dataStore.favorites.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Địa điểm yêu thích")
                                        .font(.headline)
                                        .padding(.horizontal)

                                    ForEach(dataStore.favorites.prefix(5)) { fav in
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
                                                Image(systemName: "star.fill")
                                                    .foregroundColor(.yellow)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(fav.name)
                                                        .font(.subheadline.bold())
                                                        .foregroundColor(AppTheme.textPrimary)
                                                    Text(fav.address)
                                                        .font(.caption)
                                                        .foregroundColor(.secondary)
                                                        .lineLimit(1)
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                            .padding()
                                            .background(AppTheme.surfaceSecondary)
                                            .clipShape(RoundedRectangle(cornerRadius: 14))
                                            .padding(.horizontal)
                                        }
                                    }
                                }
                            }

                            // Lịch sử tìm kiếm
                            if !dataStore.searchHistory.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Tìm kiếm gần đây")
                                            .font(.headline)
                                        Spacer()
                                        Button("Xóa") {
                                            dataStore.clearSearchHistory()
                                        }
                                        .font(.caption.bold())
                                        .foregroundColor(AppTheme.dangerRed)
                                    }
                                    .padding(.horizontal)

                                    ForEach(dataStore.searchHistory, id: \.self) { term in
                                        Button {
                                            query = term
                                            Task { await performSearch() }
                                        } label: {
                                            HStack {
                                                Image(systemName: "clock.arrow.circlepath")
                                                    .foregroundColor(.secondary)
                                                Text(term)
                                                    .foregroundColor(AppTheme.textPrimary)
                                                Spacer()
                                            }
                                            .padding(.horizontal)
                                            .padding(.vertical, 8)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 14)
                    }
                }
            }
            .navigationTitle("Tìm kiếm địa điểm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func performSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        errorText = nil
        do {
            results = try await searchService.searchPlaces(query: trimmed, near: currentCoordinate)
            if results.isEmpty {
                errorText = "Không tìm thấy địa điểm phù hợp với \"\(trimmed)\"."
            }
        } catch {
            errorText = "Lỗi tìm kiếm: \(error.localizedDescription)"
        }
        isSearching = false
    }

    private func searchCategory(_ category: POICategory) async {
        guard let center = currentCoordinate else {
            errorText = "Cần vị trí GPS hiện tại để tìm \(category.displayName) xung quanh."
            return
        }
        isSearching = true
        errorText = nil
        query = category.displayName
        do {
            results = try await searchService.searchNearby(category: category, around: center)
            if results.isEmpty {
                errorText = "Không tìm thấy \(category.displayName) trong bán kính 5 km."
            }
        } catch {
            errorText = "Lỗi tìm kiếm xung quanh: \(error.localizedDescription)"
        }
        isSearching = false
    }
}
