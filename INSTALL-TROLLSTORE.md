# Hướng dẫn cài đặt SMART NAVI bằng TrollStore (Tiếng Việt)

Tài liệu này hướng dẫn chi tiết cách kiểm tra tương thích, tải file `SMARTNAVI-TrollStore.ipa` từ GitHub Release và cài đặt lên iPhone bằng **TrollStore** mà không cần tài khoản Apple Developer trả phí.

---

## 1. Kiểm tra phiên bản iOS của iPhone

1. Mở ứng dụng **Cài đặt (Settings)** trên iPhone.
2. Chọn **Cài đặt chung (General)** → **Giới thiệu (About)**.
3. Xem mục **Phiên bản iOS (iOS Version)**.

## 2. Kiểm tra thiết bị có tương thích TrollStore hay không

- **SMART NAVI yêu cầu:** iOS **16.0** trở lên.
- **TrollStore 2 hỗ trợ các phiên bản iOS tương thích với SMART NAVI:**
  - **iOS 16.0 – 16.6.1** (hỗ trợ đầy đủ trên các thiết bị arm64 / arm64e).
  - **iOS 16.7 RC (20H18)**.
  - **iOS 17.0**.
- **Không tương thích TrollStore:** iOS 16.7 chính thức trở lên (trừ 16.7 RC & 17.0), iOS 17.0.1+, iOS 18+. Trên các phiên bản không hỗ trợ TrollStore, bạn cần cài bằng Xcode / AltStore / SideStore bằng Apple ID cá nhân.

## 3. Cài đặt TrollStore trên thiết bị tương thích

- Thực hiện theo hướng dẫn chính thức tại trang chủ dự án [TrollStore (opa334)](https://github.com/opa334/TrollStore) tùy theo chip (arm64 / arm64e) và phiên bản iOS của bạn (ví dụ: TrollInstallerX hoặc TrollMisaka trên thiết bị tương thích).
- Đảm bảo **TrollStore** và **Persistence Helper** đã hoạt động ổn định trước khi cài ứng dụng.

## 4. Tải file `SMARTNAVI-TrollStore.ipa` từ GitHub Release

1. Mở Safari trên iPhone và truy cập trang phát hành chính thức:
   `https://github.com/HuyTranst/SmartNavi/releases`
2. Chọn bản phát hành **SMART NAVI iOS** mới nhất.
3. Trong mục **Assets**, nhấn vào **`SMARTNAVI-TrollStore.ipa`** để tải về ứng dụng **Tệp (Files)** trên iPhone.

*(Trường hợp tải từ GitHub Actions Artifact: tải file `.zip`, giải nén trong ứng dụng Tệp để lấy file `SMARTNAVI-TrollStore.ipa`.)*

## 5. Mở TrollStore và cài đặt

1. Mở ứng dụng **TrollStore** trên iPhone.
2. Nhấn biểu tượng dấu **`+`** ở góc trên bên phải.
3. Chọn **Install IPA File**.
4. Chọn file **`SMARTNAVI-TrollStore.ipa`** vừa tải về trong thư mục Tải về (Downloads).
5. Nhấn **Install** và chờ vài giây để TrollStore hoàn tất cài đặt.

## 6. Kiểm tra ứng dụng sau khi cài đặt

1. Quay lại màn hình chính và mở **SMART NAVI**.
2. Khi được hỏi quyền **Vị trí (Location)**, chọn **Cho phép khi dùng ứng dụng (Allow While Using App)** — nếu muốn dẫn đường khi khóa màn hình, vào **Cài đặt → SMART NAVI → Vị trí → Luôn luôn (Always)**.
3. Kiểm tra bản đồ hiển thị chấm xanh GPS thực tế, thử tìm kiếm một địa điểm tại Việt Nam và nhấn **BẮT ĐẦU** để kiểm tra giọng nói tiếng Việt.
4. Thử nhấn biểu tượng **Camera đỏ** trên bản đồ để ghim 1 điểm Camera phạt nguội và kiểm tra hiển thị vòng tròn cảnh báo 200m.

## 7. Lưu ý tương thích riêng khi cài qua TrollStore

| Thành phần | Trạng thái trên TrollStore | Ghi chú |
|---|---|---|
| Bản đồ, GPS thực, Định tuyến xe máy VN | Hoạt động đầy đủ | Không cần chứng chỉ trả phí |
| Giọng nói tiếng Việt & GPS khóa màn hình | Hoạt động đầy đủ | Cần cấp quyền Vị trí "Luôn luôn" |
| Cảnh báo Camera phạt nguội (200m) trên iPhone | Hoạt động đầy đủ | Lưu cục bộ trên máy |
| Dynamic Island / Live Activities | Phụ thuộc phiên bản iOS | Yêu cầu iOS 16.1+; một số máy iOS 16.x cài qua TrollStore có thể bị hệ thống giới hạn Live Activity nếu không có provisioning profile chính thức |
| Ứng dụng Apple Watch (`SmartNaviWatch`) | **Không** tự cài qua TrollStore | TrollStore chỉ áp dụng trên iOS, không áp dụng trên watchOS. Để cài lên Apple Watch thật, cần build & ký bằng Xcode |

## 8. Hướng dẫn cập nhật phiên bản mới

1. Tải file `SMARTNAVI-TrollStore.ipa` của phiên bản mới hơn từ mục **Releases**.
2. Mở **TrollStore** → **`+`** → **Install IPA File** → chọn file IPA mới.
3. TrollStore sẽ tự động cài đè (nâng cấp) lên bản cũ mà **vẫn giữ nguyên** toàn bộ địa điểm yêu thích, lịch sử hành trình và danh sách Camera phạt nguội đã lưu của bạn.
4. Khuyến nghị: Trước khi cập nhật bản lớn, vào **Cài đặt → Tạo bản sao lưu dữ liệu (JSON)** để lưu thêm một bản dự phòng.
