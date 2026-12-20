import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit
#endif

// MARK: - Home Screen Quick Navigation Widget

struct SmartNaviWidgetEntry: TimelineEntry {
    let date: Date
    let savedCamerasCount: Int
    let favoritesCount: Int
}

struct SmartNaviWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> SmartNaviWidgetEntry {
        SmartNaviWidgetEntry(date: Date(), savedCamerasCount: 0, favoritesCount: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (SmartNaviWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SmartNaviWidgetEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> SmartNaviWidgetEntry {
        // Đọc số lượng từ App Group container nếu có
        let fm = FileManager.default
        var cams = 0
        var favs = 0
        if let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: "group.com.huytranst.smartnavi") {
            let base = groupURL.appendingPathComponent("SmartNaviData", isDirectory: true)
            if let data = try? Data(contentsOf: base.appendingPathComponent("speed_cameras.json")),
               let arr = try? JSONSerialization.jsonObject(with: data) as? [Any] {
                cams = arr.count
            }
            if let data = try? Data(contentsOf: base.appendingPathComponent("favorites.json")),
               let arr = try? JSONSerialization.jsonObject(with: data) as? [Any] {
                favs = arr.count
            }
        }
        return SmartNaviWidgetEntry(date: Date(), savedCamerasCount: cams, favoritesCount: favs)
    }
}

struct SmartNaviHomeWidgetView: View {
    var entry: SmartNaviWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "location.north.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                Text("SMART NAVI")
                    .font(.headline.bold())
                Spacer()
            }
            Text("Dẫn đường GPS Việt Nam")
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            HStack(spacing: 12) {
                Label("\(entry.favoritesCount)", systemImage: "star.fill")
                    .font(.caption.bold())
                    .foregroundColor(.yellow)
                Label("\(entry.savedCamerasCount) Cam", systemImage: "camera.metering.center.weighted")
                    .font(.caption.bold())
                    .foregroundColor(.red)
            }
        }
        .padding()
        .background(Color(uiColor: .systemBackground))
    }
}

struct SmartNaviHomeWidget: Widget {
    let kind: String = "SmartNaviHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SmartNaviWidgetProvider()) { entry in
            SmartNaviHomeWidgetView(entry: entry)
        }
        .configurationDisplayName("SMART NAVI")
        .description("Truy cập nhanh dẫn đường GPS và Camera phạt nguội.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Live Activity & Dynamic Island

#if canImport(ActivityKit)
@available(iOS 16.1, *)
struct SmartNaviLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NavigationActivityAttributes.self) { context in
            // Màn hình khóa (Lock Screen Banner)
            VStack(spacing: 8) {
                if let cam = context.state.activeCameraName {
                    HStack {
                        Image(systemName: "camera.metering.center.weighted")
                        Text("Cảnh báo Camera phạt nguội: \(cam)")
                            .font(.caption.bold())
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.red)
                    .clipShape(Capsule())
                }

                HStack(spacing: 12) {
                    Image(systemName: context.state.maneuverSymbol)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 48, height: 48)
                        .background(Color.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.distanceToTurnText)
                            .font(.title3.bold())
                        Text(context.state.instruction)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ETA \(context.state.etaText)")
                            .font(.headline.bold())
                            .foregroundColor(.green)
                        Text(context.state.remainingDistanceText)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.maneuverSymbol)
                        .font(.title2.bold())
                        .foregroundColor(.blue)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("ETA \(context.state.etaText)")
                        .font(.subheadline.bold())
                        .foregroundColor(.green)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.distanceToTurnText)
                            .font(.headline.bold())
                        Text(context.state.instruction)
                            .font(.caption)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("Đích: \(context.attributes.destinationName)")
                            .font(.caption2)
                            .lineLimit(1)
                        Spacer()
                        Text(context.state.remainingDistanceText)
                            .font(.caption2.bold())
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.maneuverSymbol)
                    .foregroundColor(.blue)
            } compactTrailing: {
                Text(context.state.distanceToTurnText)
                    .font(.caption2.bold())
            } minimal: {
                Image(systemName: context.state.maneuverSymbol)
                    .foregroundColor(.blue)
            }
        }
    }
}
#endif

@main
struct SmartNaviWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SmartNaviHomeWidget()
        #if canImport(ActivityKit)
        if #available(iOS 16.1, *) {
            SmartNaviLiveActivityWidget()
        }
        #endif
    }
}
