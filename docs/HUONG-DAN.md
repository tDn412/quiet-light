# Hướng dẫn sử dụng Quiet Light

Quiet Light là gói shader cho [Horizon](https://playhorizon.dev): thêm bóng nắng, ánh sáng ấm, nước phản chiếu, gió và màu
sắc tự nhiên. Không cần card đồ họa có ray tracing.

## Chọn bản nào

| Bản | Đèn đặt trong thế giới | Độ mượt |
| --- | --- | --- |
| **Quiet Light** (nên dùng) | luôn màu ấm | không khựng theo mỗi 16 block |
| **Quiet Light: coloured lamps** | có màu riêng: lửa linh hồn xanh, redstone đỏ | có thể khựng nhẹ mỗi khi đi qua 16 block |

Đèn **cầm trên tay** được thiết kế để có màu riêng ở cả hai bản.

## Cài đặt

Bản 0.8.0 chưa phát hành, nên cần tự đóng gói: chạy `tools/pack.sh` (bản chính) hoặc `tools/pack.sh lamps` (bản đèn màu).
File `.hshader` nằm trong thư mục `dist`.

1. Trong Horizon, mở **Options → Video Settings → Shaders → Open Pack Folder**.
2. Chép file `.hshader` vào thư mục vừa mở.
3. Vào **Shader Packs…**, chọn **Quiet Light**.

## Nếu máy chạy chậm

Thử lần lượt, mỗi lần một mục:

1. **Quality** → Low.
2. **Shadow distance** → 48, và **Shadow resolution** → 1024 nếu đã tăng lên.
3. **Water reflections** → tắt.
4. Giảm tỉ lệ độ phân giải của Horizon xuống 75%.
5. **Light shafts** và **Glow** → 0.
6. **Shadows** → tắt. Nhẹ đi nhiều nhất, nhưng hình cũng khác đi nhiều nhất.

Muốn hình chạy đều, hãy giới hạn fps thấp hơn một chút so với mức máy đạt được.

## Các tùy chọn

### Chung

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Quality | Medium | Low nhanh nhất: bóng cạnh cứng, không có tia nắng. High mịn hơn |

### Ánh sáng và bóng (Light and shadows)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Shadows | bật | bóng từ mặt trời và mặt trăng |
| Mob shadows | bật | sinh vật và người chơi cũng có bóng |
| Shadow strength | 0.85 | độ đậm của bóng; 0 là ánh sáng gốc của game |
| Shadow softness | 1.0 | độ nhòe của viền bóng |
| Shadow resolution | 1024 | cao hơn thì bóng nét hơn nhưng chậm hơn |
| Shadow distance | 64 | bóng hiện xa bao nhiêu block |
| Coloured light | 0.8 | mức màu riêng của đèn; 0 là mọi đèn đều ấm như nhau |
| Smooth edges | bật | làm mịn răng cưa ở viền, giữ nét hoa văn của block |
| Light shafts | 0.5 | tia nắng xuyên qua cây và cửa sổ |
| Glow | 0.4 | quầng sáng quanh vật sáng |
| Sunset colour | 0.7 | độ vàng của trời khi mặt trời thấp |
| Water | bật | sóng, ánh nắng lấp lánh, nước trong ở chỗ nông và sẫm ở chỗ sâu |
| Water reflections | bật | mặt nước phản chiếu cảnh vật; khá nặng |
| Wind | 1.0 | lá và cây cỏ đung đưa; 0 là đứng yên |
| Wet ground | bật | mưa làm đất sẫm lại và có vũng nước |

### Màu sắc (Colour)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Exposure | 0 | sáng hoặc tối toàn hình |
| Temperature | 0 | kéo phải ấm hơn, kéo trái lạnh hơn |
| Tint | 0 | kéo trái ngả xanh lá, kéo phải ngả hồng tím |
| Contrast | 1.08 | độ tương phản; 1.0 là trung tính |
| Vibrance | 0.15 | làm tươi những màu nhạt |
| Saturation | 1.05 | độ đậm màu chung; 1.0 là như game gốc |
| Vignette | 0.25 | làm tối bốn góc |
| Grain | 0 | hạt nhiễu kiểu phim |

## Câu hỏi thường gặp

**Vì sao bản đèn màu bị khựng?** Để biết màu của các đèn đặt gần bạn, Horizon phải tính lại cả một vùng sau mỗi 16 block và
hình dừng lại chờ. Việc này nằm trong Horizon nên gói shader không tự sửa được. Dùng bản chính là hết.

**Vì sao vừa đổi shader thì fps lên xuống?** Horizon tự thử hai cách vẽ rồi giữ cách nhanh hơn. Hãy đợi khoảng 10 giây.

**Vì sao có hồ không phản chiếu cảnh vật?** Tấm gương nước chỉ đúng với một độ cao. Nước ở độ cao khác chỉ phản chiếu bầu trời.

Tài liệu kỹ thuật bằng tiếng Anh: [cách hoạt động](HOW-IT-WORKS.md), [hiệu năng](PERFORMANCE.md),
[phát triển](DEVELOPING.md), [lịch sử thay đổi](../CHANGELOG.md).
