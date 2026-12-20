# SMART NAVI iOS

Ứng dụng dẫn đường GPS thông minh phát triển hoàn toàn bằng **Swift 6 & SwiftUI** dành riêng cho **iPhone**, tối ưu cho giao thông **Việt Nam** (đặc biệt là **Xe máy**), tích hợp **Cảnh báo Camera Phạt Nguội (200m)**, đồng bộ **Apple Watch**, **Dynamic Island / Live Activities**, **Bản đồ Offline** và tự động build file **IPA cho TrollStore** qua **GitHub Actions**.

---

## Tính năng chính

1. **Bản đồ & GPS thực tế (CoreLocation + MapKit + OpenStreetMap)**
   - Hiển thị vị trí GPS thực liên tục, tốc độ (`km/h`), hướng di chuyển, tên đường hiện tại.
   - Chế độ bản đồ **2D / 3D nghiêng**, tự động xoay theo hướng đi khi dẫn đường.
   - Hỗ trợ chuyển đổi lớp bản đồ: **OpenStreetMap (chi tiết hẻm/đường Việt Nam)**, Apple Tiêu chuẩn, Vệ tinh, Kết hợp.
   - Hỗ trợ **GPS nền khi khóa màn hình** (`UIBackgroundModes: location, audio`).

2. **Định tuyến thực tế tại Việt Nam (Ưu tiên Xe máy)**
   - **Valhalla OpenStreetMap (`costing: "motorcycle"`)**: Tôn trọng luật cấm xe máy trên cao tốc tại Việt Nam, trả về tuyến chính + tuyến thay thế và chỉ dẫn tiếng Việt `vi-VN` (không cần API Key).
   - **Tự động dự phòng**: GraphHopper (nếu người dùng nhập API Key trong Cài đặt) → OSRM → Apple MapKit (có cảnh báo minh bạch nếu dịch vụ dự phòng không tách riêng luật xe máy).
   - Hỗ trợ đủ 4 phương tiện: **Xe máy**, **Ô tô**, **Xe đạp**, **Đi bộ**.

3. **Tìm kiếm địa điểm & 9 danh mục xung quanh**
   - Tìm địa chỉ, tên đường, địa điểm, hoặc nhập trực tiếp tọa độ (`10.7769, 106.7009`).
   - 9 danh mục nhanh: **Trạm xăng**, **Trạm sạc điện**, **Trạm đổi pin**, **Bệnh viện**, **Nhà thuốc**, **ATM**, **Nhà hàng**, **Quán cà phê**, **Bãi đỗ xe**.

4. **Cảnh báo Camera Phạt Nguội (Người dùng tự ghim & lưu trên máy)**
   - Ghim vị trí Camera phạt nguội bằng 1 chạm tại vị trí GPS hiện tại hoặc **nhấn giữ trực tiếp lên bản đồ**.
   - Tùy chỉnh giới hạn tốc độ (`40–120 km/h`) và bán kính cảnh báo (mặc định **200m**).
   - Khi xe tiến vào vùng **≤ 200m**: Hiển thị banner đỏ đếm ngược khoảng cách, đọc cảnh báo giọng nói tiếng Việt, rung iPhone và gửi lệnh **rung cảnh báo sang Apple Watch**.

5. **Dẫn đường thời gian thực & Giọng nói tiếng Việt**
   - `AVSpeechSynthesizer` tiếng Việt (`vi-VN`), tự động hạ nhỏ nhạc nền (`duckOthers`), hoạt động khi màn hình khóa.
   - Tự động phát hiện đi sai tuyến (lọc sai số GPS `≤ 65m` & xác nhận 3 điểm liên tiếp để tránh tính lại tuyến giả).

6. **Apple Watch (`SmartNaviWatch`) & WatchConnectivity**
   - Đồng bộ hướng rẽ lớn, khoảng cách, tên đường, ETA, tốc độ và rung cảnh báo Camera phạt nguội 200m.
   - *Lưu ý minh bạch:* TrollStore chỉ cài được ứng dụng lên iPhone (CoreTrust trên iOS); để cài target `SmartNaviWatch` lên Apple Watch thật cần ký bằng Xcode/Apple Developer.

7. **Bản đồ Offline & Cảnh báo giao thông**
   - Tải/xóa bản đồ nền OpenStreetMap theo tỉnh/thành phố Việt Nam (TP.HCM, Hà Nội, Đà Nẵng, Hải Phòng, Cần Thơ, Nha Trang, Đà Lạt, Vũng Tàu, Huế) để **xem bản đồ khi mất Internet**.
   - Báo cáo & hiển thị sự cố giao thông: Giới hạn tốc độ, Camera, Ùn tắc, Tai nạn, Đường ngập.

---

## Cài đặt bằng TrollStore

Tải file `SMARTNAVI-TrollStore.ipa` mới nhất tại mục **[Releases](https://github.com/HuyTranst/SmartNavi/releases)** và xem hướng dẫn từng bước tại [INSTALL-TROLLSTORE.md](INSTALL-TROLLSTORE.md).

## Kiến trúc mã nguồn

```text
SmartNavi/
  App/                 # Điểm khởi chạy SmartNaviApp
  Core/                # Theme, Extensions (Polyline6, Haversine), Protocols
  Models/              # Domain Models (Route, Vehicle, SpeedCamera, POI...)
  Location/            # LocationManager (CoreLocation + Background GPS)
  Maps/                # MapService, SmartMapView, OfflineAwareOSMTileOverlay
  Search/              # SearchService (Nominatim + MapKit LocalSearch)
  Services/            # RoutingService (Valhalla/OSRM/GraphHopper), SpeedCameraAlertService, OfflineMapManager, TrafficService, NetworkMonitor
  Navigation/          # NavigationManager (Real-time Turn-by-Turn & Off-route)
  Speech/              # VoiceGuidanceService (AVSpeechSynthesizer vi-VN)
  WatchConnectivity/   # WatchConnectivityManager (iPhone <-> Watch)
  LiveActivities/      # NavigationActivityAttributes, LiveActivityManager
  Storage/             # LocalDataStore (JSON cục bộ + App Group + Export)
  Features/            # 12 màn hình SwiftUI chuyên biệt
  Tests/               # Unit Tests
SmartNaviWatch/        # Ứng dụng đồng hành watchOS (SwiftUI)
SmartNaviWidgets/      # Dynamic Island, Live Activities & Home Screen Widget
project.yml            # Cấu hình XcodeGen
.github/workflows/     # CI/CD tự động build & phát hành TrollStore IPA
```

## Bảo mật & Quyền riêng tư
- **Không** lưu bất kỳ API Key hay mật khẩu nào trong mã nguồn.
- Không yêu cầu đăng nhập; toàn bộ dữ liệu yêu thích, lịch sử, camera phạt nguội lưu cục bộ trên iPhone và có thể xuất JSON hoặc xóa sạch bất cứ lúc nào.
