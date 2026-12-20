import SwiftUI

/// Giao diện dẫn đường trực quan, dễ đọc trên Apple Watch.
struct WatchNavigationView: View {
    @StateObject private var receiver = WatchSessionReceiver()

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // Cảnh báo Camera phạt nguội (ưu tiên hiển thị nổi bật màu đỏ)
                if let camName = receiver.cameraAlertName {
                    VStack(spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "camera.metering.center.weighted")
                                .font(.headline)
                            Text("CAMERA PHẠT NGUỘI")
                                .font(.caption2.bold())
                        }
                        Text(camName)
                            .font(.caption.bold())
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                        HStack(spacing: 8) {
                            if let dist = receiver.cameraDistance {
                                Text("Còn \(dist) m")
                                    .font(.headline.bold())
                            }
                            if let limit = receiver.cameraSpeedLimit, limit > 0 {
                                Text("\(limit) km/h")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.25))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(Color.red)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if receiver.phase == "navigating" || receiver.phase == "rerouting" || receiver.phase == "paused" {
                    // Mũi tên chỉ đường lớn + Khoảng cách rẽ
                    HStack(spacing: 10) {
                        Image(systemName: receiver.maneuverSymbol)
                            .font(.system(size: 36, weight: .bold))
                            .foregroundColor(.blue)
                            .frame(width: 46, height: 46)
                            .background(Color.blue.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(formatMeters(receiver.distanceToTurn))
                                .font(.title3.bold())
                                .foregroundColor(.white)
                            Text(receiver.maneuverAction)
                                .font(.caption2)
                                .foregroundColor(.cyan)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }

                    // Tên đường tiếp theo
                    if !receiver.streetName.isEmpty {
                        Text(receiver.streetName)
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }

                    Divider()

                    // ETA, quãng đường còn lại & tốc độ
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ETA \(receiver.eta)")
                                .font(.footnote.bold())
                                .foregroundColor(.green)
                            Text(formatMeters(receiver.remainingDistance))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(receiver.speedKmh)")
                                .font(.title3.bold())
                                .foregroundColor(.white)
                            Text("km/h")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                } else {
                    // Trạng thái chờ
                    VStack(spacing: 8) {
                        Image(systemName: "location.north.circle.fill")
                            .font(.system(size: 38))
                            .foregroundColor(.blue)
                        Text("SMART NAVI")
                            .font(.headline)
                        Text(receiver.isConnectedToPhone ? "Đã kết nối iPhone" : "Đang chờ iPhone...")
                            .font(.caption2)
                            .foregroundColor(receiver.isConnectedToPhone ? .green : .orange)
                        Text("Bắt đầu dẫn đường trên iPhone để đồng bộ chỉ dẫn & cảnh báo rung.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 6)
        }
    }

    private func formatMeters(_ meters: Double) -> String {
        if meters < 1000 {
            return "\(max(10, Int((meters / 10).rounded()) * 10)) m"
        }
        return String(format: "%.1f km", meters / 1000.0)
    }
}
