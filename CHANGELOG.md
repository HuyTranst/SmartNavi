# Lịch sử phiên bản (CHANGELOG)

## v1.0.0 — Phiên bản đầu tiên (Initial Release)
- **Kiến trúc iOS Native:** Swift 6 + SwiftUI, iOS Deployment Target 16.0+ (tương thích rộng với các máy TrollStore iOS 16.0–16.6.1 và 17.0).
- **Bản đồ & GPS thực tế:** Tích hợp CoreLocation + MapKit + lớp phủ OpenStreetMap (OSM) chi tiết tại Việt Nam, hỗ trợ chế độ 2D/3D, xoay theo hướng di chuyển, GPS chạy nền khi khóa màn hình.
- **Định tuyến tại Việt Nam:** Tích hợp Valhalla OpenStreetMap hỗ trợ thực tế **Xe máy** (tránh cao tốc cấm xe máy), Ô tô, Xe đạp, Đi bộ, kèm cơ chế dự phòng minh bạch (GraphHopper / OSRM / Apple MapKit).
- **Tìm kiếm địa điểm:** Hỗ trợ tìm địa chỉ, tên đường, tọa độ GPS và 9 danh mục xung quanh (Trạm xăng, Trạm sạc điện, Trạm đổi pin, Bệnh viện, Nhà thuốc, ATM, Nhà hàng, Quán cà phê, Bãi đỗ xe).
- **Dẫn đường thời gian thực & Giọng nói tiếng Việt:** `AVSpeechSynthesizer` tiếng Việt, tự động phát hiện lệch tuyến có lọc nhiễu GPS.
- **Cảnh báo Camera Phạt Nguội:** Cho phép người dùng tự ghim & lưu vị trí camera vào máy, tự động cảnh báo giọng nói, rung iPhone và gửi rung sang Apple Watch trong bán kính 200m.
- **Apple Watch & WatchConnectivity:** Ứng dụng đồng hành `SmartNaviWatch` hiển thị mũi tên rẽ lớn, khoảng cách, ETA, tốc độ và rung cảnh báo camera phạt nguội.
- **Dynamic Island, Live Activities & Widget:** Target `SmartNaviWidgets` cho iOS 16.1+.
- **Bản đồ Offline & Cảnh báo giao thông:** Tải/xóa bản đồ nền OSM theo tỉnh/thành phố Việt Nam; báo cáo sự cố giao thông.
- **CI/CD GitHub Actions:** Tự động kiểm thử Unit Test, build iOS & watchOS, ký Ad-Hoc và đóng gói `SMARTNAVI-TrollStore.ipa` phát hành lên GitHub Releases.
