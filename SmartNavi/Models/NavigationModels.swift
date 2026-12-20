import Foundation
import CoreLocation

/// Tọa độ có thể mã hóa JSON/SwiftData.
struct GeoPoint: Codable, Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }
}

/// Phương tiện hỗ trợ định tuyến tại Việt Nam.
enum VehicleType: String, CaseIterable, Codable, Identifiable, Sendable {
    case motorbike
    case car
    case bicycle
    case walking

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .motorbike: return "Xe máy"
        case .car: return "Ô tô"
        case .bicycle: return "Xe đạp"
        case .walking: return "Đi bộ"
        }
    }

    var systemImage: String {
        switch self {
        case .motorbike: return "scooter"
        case .car: return "car.fill"
        case .bicycle: return "bicycle"
        case .walking: return "figure.walk"
        }
    }

    var descriptionText: String {
        switch self {
        case .motorbike: return "Tránh cao tốc cấm xe máy, ưu tiên tuyến phù hợp tại VN"
        case .car: return "Ưu tiên đường lớn, quốc lộ và cao tốc cho ô tô"
        case .bicycle: return "Ưu tiên đường bằng phẳng và làn xe đạp"
        case .walking: return "Tuyến đường ngắn nhất cho người đi bộ"
        }
    }

    /// Valhalla costing tương ứng.
    var valhallaCosting: String {
        switch self {
        case .motorbike: return "motorcycle"
        case .car: return "auto"
        case .bicycle: return "bicycle"
        case .walking: return "pedestrian"
        }
    }
}

/// 9 danh mục địa điểm xung quanh bắt buộc.
enum POICategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case gasStation = "gas_station"
    case evCharging = "ev_charging"
    case batterySwap = "battery_swap"
    case hospital = "hospital"
    case pharmacy = "pharmacy"
    case atm = "atm"
    case restaurant = "restaurant"
    case cafe = "cafe"
    case parking = "parking"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gasStation: return "Trạm xăng"
        case .evCharging: return "Trạm sạc điện"
        case .batterySwap: return "Trạm đổi pin"
        case .hospital: return "Bệnh viện"
        case .pharmacy: return "Nhà thuốc"
        case .atm: return "ATM"
        case .restaurant: return "Nhà hàng"
        case .cafe: return "Quán cà phê"
        case .parking: return "Bãi đỗ xe"
        }
    }

    var systemImage: String {
        switch self {
        case .gasStation: return "fuelpump.fill"
        case .evCharging: return "bolt.car.fill"
        case .batterySwap: return "battery.100.bolt"
        case .hospital: return "cross.case.fill"
        case .pharmacy: return "pills.fill"
        case .atm: return "banknote.fill"
        case .restaurant: return "fork.knife"
        case .cafe: return "cup.and.saucer.fill"
        case .parking: return "parkingsign.circle.fill"
        }
    }

    /// Từ khóa tìm kiếm bằng tiếng Việt & OSM tags tại Việt Nam.
    var searchKeywords: [String] {
        switch self {
        case .gasStation: return ["trạm xăng", "cây xăng", "petrolimex"]
        case .evCharging: return ["trạm sạc vinfast", "trạm sạc điện", "charging station"]
        case .batterySwap: return ["trạm đổi pin", "đổi pin xe máy điện", "vinfast đổi pin", "selex"]
        case .hospital: return ["bệnh viện", "hospital"]
        case .pharmacy: return ["nhà thuốc", "long châu", "pharmacity"]
        case .atm: return ["ATM", "ngân hàng"]
        case .restaurant: return ["nhà hàng", "quán ăn"]
        case .cafe: return ["quán cà phê", "coffee"]
        case .parking: return ["bãi đỗ xe", "bãi gửi xe", "parking"]
        }
    }

    var osmAmenityTag: String {
        switch self {
        case .gasStation: return "fuel"
        case .evCharging: return "charging_station"
        case .batterySwap: return "charging_station"
        case .hospital: return "hospital"
        case .pharmacy: return "pharmacy"
        case .atm: return "atm"
        case .restaurant: return "restaurant"
        case .cafe: return "cafe"
        case .parking: return "parking"
        }
    }
}

/// Kết quả tìm kiếm địa điểm thực tế.
struct PlaceResult: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let name: String
    let address: String
    let coordinate: GeoPoint
    let category: POICategory?
    let distanceMeters: Double?

    init(
        id: UUID = UUID(),
        name: String,
        address: String,
        coordinate: GeoPoint,
        category: POICategory? = nil,
        distanceMeters: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.coordinate = coordinate
        self.category = category
        self.distanceMeters = distanceMeters
    }
}

/// Loại thao tác rẽ trong dẫn đường.
enum ManeuverType: String, Codable, Sendable {
    case depart
    case straight
    case slightRight
    case right
    case sharpRight
    case slightLeft
    case left
    case sharpLeft
    case uTurn
    case roundabout
    case arrive

    var symbolName: String {
        switch self {
        case .depart: return "location.north.fill"
        case .straight: return "arrow.up"
        case .slightRight: return "arrow.up.right"
        case .right: return "arrow.turn.up.right"
        case .sharpRight: return "arrow.uturn.right"
        case .slightLeft: return "arrow.up.left"
        case .left: return "arrow.turn.up.left"
        case .sharpLeft: return "arrow.uturn.left"
        case .uTurn: return "arrow.uturn.down"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .arrive: return "flag.checkered"
        }
    }

    var vietnameseAction: String {
        switch self {
        case .depart: return "Xuất phát"
        case .straight: return "Đi thẳng"
        case .slightRight: return "Chếch sang phải"
        case .right: return "Rẽ phải"
        case .sharpRight: return "Rẽ ngoặt phải"
        case .slightLeft: return "Chếch sang trái"
        case .left: return "Rẽ trái"
        case .sharpLeft: return "Rẽ ngoặt trái"
        case .uTurn: return "Quay đầu khi có thể"
        case .roundabout: return "Đi vào vòng xuyến"
        case .arrive: return "Bạn đã đến nơi"
        }
    }
}

/// Một bước chỉ dẫn trong tuyến đường.
struct RouteManeuver: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let instruction: String
    let streetName: String
    let distanceMeters: Double
    let durationSeconds: TimeInterval
    let type: ManeuverType
    let location: GeoPoint
    let beginShapeIndex: Int
    let endShapeIndex: Int

    init(
        id: UUID = UUID(),
        instruction: String,
        streetName: String,
        distanceMeters: Double,
        durationSeconds: TimeInterval,
        type: ManeuverType,
        location: GeoPoint,
        beginShapeIndex: Int = 0,
        endShapeIndex: Int = 0
    ) {
        self.id = id
        self.instruction = instruction
        self.streetName = streetName
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.type = type
        self.location = location
        self.beginShapeIndex = beginShapeIndex
        self.endShapeIndex = endShapeIndex
    }
}

/// Tuyến đường hoàn chỉnh từ dịch vụ định tuyến thực.
struct NavigationRoute: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let summary: String
    let providerName: String
    let vehicle: VehicleType
    let distanceMeters: Double
    let durationSeconds: TimeInterval
    let coordinates: [GeoPoint]
    let maneuvers: [RouteManeuver]
    let warningMessage: String?

    init(
        id: UUID = UUID(),
        summary: String,
        providerName: String,
        vehicle: VehicleType,
        distanceMeters: Double,
        durationSeconds: TimeInterval,
        coordinates: [GeoPoint],
        maneuvers: [RouteManeuver],
        warningMessage: String? = nil
    ) {
        self.id = id
        self.summary = summary
        self.providerName = providerName
        self.vehicle = vehicle
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.coordinates = coordinates
        self.maneuvers = maneuvers
        self.warningMessage = warningMessage
    }

    var clCoordinates: [CLLocationCoordinate2D] {
        coordinates.map { $0.coordinate }
    }
}

/// Trạng thái hành trình dẫn đường.
enum NavigationPhase: String, Codable, Sendable {
    case idle
    case previewing
    case navigating
    case paused
    case rerouting
    case arrived
}

/// Mức độ ưu tiên giọng nói.
enum VoicePriority: Int, Sendable {
    case normal = 0
    case high = 1
    case urgent = 2
}

/// Địa điểm yêu thích lưu cục bộ.
struct FavoritePlace: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var address: String
    var coordinate: GeoPoint
    var label: String // Nhà, Cơ quan, Khác...
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        address: String,
        coordinate: GeoPoint,
        label: String = "Yêu thích",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.coordinate = coordinate
        self.label = label
        self.createdAt = createdAt
    }
}

/// Lịch sử hành trình.
struct TripHistoryItem: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let destinationName: String
    let destinationAddress: String
    let destinationCoordinate: GeoPoint
    let vehicle: VehicleType
    let distanceMeters: Double
    let durationSeconds: TimeInterval
    let startedAt: Date
    let completed: Bool

    init(
        id: UUID = UUID(),
        destinationName: String,
        destinationAddress: String,
        destinationCoordinate: GeoPoint,
        vehicle: VehicleType,
        distanceMeters: Double,
        durationSeconds: TimeInterval,
        startedAt: Date = Date(),
        completed: Bool = true
    ) {
        self.id = id
        self.destinationName = destinationName
        self.destinationAddress = destinationAddress
        self.destinationCoordinate = destinationCoordinate
        self.vehicle = vehicle
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.startedAt = startedAt
        self.completed = completed
    }
}

/// Camera phạt nguội do người dùng tự định vị & lưu vào máy (cảnh báo trước 200m + rung Apple Watch).
struct SpeedCamera: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var streetName: String
    var coordinate: GeoPoint
    var speedLimitKmh: Int?
    var alertRadiusMeters: Double
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        streetName: String = "",
        coordinate: GeoPoint,
        speedLimitKmh: Int? = 50,
        alertRadiusMeters: Double = 200.0,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.streetName = streetName
        self.coordinate = coordinate
        self.speedLimitKmh = speedLimitKmh
        self.alertRadiusMeters = alertRadiusMeters
        self.note = note
        self.createdAt = createdAt
    }
}

/// Loại sự cố giao thông.
enum TrafficIncidentType: String, CaseIterable, Codable, Identifiable, Sendable {
    case speedLimit = "speed_limit"
    case speedCamera = "speed_camera"
    case congestion = "congestion"
    case accident = "accident"
    case flood = "flood"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .speedLimit: return "Giới hạn tốc độ"
        case .speedCamera: return "Camera giao thông"
        case .congestion: return "Ùn tắc giao thông"
        case .accident: return "Tai nạn"
        case .flood: return "Đường ngập nước"
        }
    }

    var systemImage: String {
        switch self {
        case .speedLimit: return "speedometer"
        case .speedCamera: return "camera.metering.center.weighted"
        case .congestion: return "car.2.fill"
        case .accident: return "exclamationmark.triangle.fill"
        case .flood: return "water.waves"
        }
    }
}

/// Sự cố giao thông do người dùng báo cáo / lưu cục bộ.
struct TrafficIncident: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let type: TrafficIncidentType
    let title: String
    let description: String
    let coordinate: GeoPoint
    let reportedAt: Date
    let speedLimitKmh: Int?

    init(
        id: UUID = UUID(),
        type: TrafficIncidentType,
        title: String,
        description: String = "",
        coordinate: GeoPoint,
        reportedAt: Date = Date(),
        speedLimitKmh: Int? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.description = description
        self.coordinate = coordinate
        self.reportedAt = reportedAt
        self.speedLimitKmh = speedLimitKmh
    }
}

/// Chế độ hiển thị bản đồ.
enum MapLayerStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case openStreetMap = "osm"
    case appleStandard = "apple_standard"
    case appleSatellite = "apple_satellite"
    case appleHybrid = "apple_hybrid"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openStreetMap: return "OpenStreetMap (VN chi tiết)"
        case .appleStandard: return "Apple Tiêu chuẩn"
        case .appleSatellite: return "Vệ tinh"
        case .appleHybrid: return "Kết hợp"
        }
    }
}

/// Cài đặt người dùng lưu cục bộ.
struct AppSettings: Codable, Sendable {
    var preferredVehicle: VehicleType = .motorbike
    var mapStyle: MapLayerStyle = .openStreetMap
    var is3DModeEnabled: Bool = true
    var voiceEnabled: Bool = true
    var voiceVolume: Float = 1.0
    var voiceAlertDistanceMeters: Double = 200.0
    var speedCameraAlertEnabled: Bool = true
    var speedCameraAlertRadiusMeters: Double = 200.0
    var speedLimitWarningKmh: Int = 60
    var darkModePreference: Int = 0 // 0: Hệ thống, 1: Tối, 2: Sáng
    var customValhallaURL: String = ""
    var graphHopperAPIKey: String = ""
    var backgroundLocationEnabled: Bool = true
}
