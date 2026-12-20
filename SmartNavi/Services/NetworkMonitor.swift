import Foundation
import Network
import Combine

/// Giám sát kết nối Internet thời gian thực để cảnh báo mất mạng và chuyển sang bản đồ Offline.
@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected: Bool = true
    @Published private(set) var connectionType: String = "Đang kiểm tra"

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.huytranst.smartnavi.network")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let type: String
            if path.usesInterfaceType(.wifi) {
                type = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                type = "4G/5G"
            } else if path.usesInterfaceType(.wiredEthernet) {
                type = "Ethernet"
            } else {
                type = connected ? "Trực tuyến" : "Không có mạng"
            }

            Task { @MainActor [weak self] in
                self?.isConnected = connected
                self?.connectionType = type
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
