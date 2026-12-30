# Hướng dẫn sử dụng Quiet Light

Quiet Light là gói shader cho [Horizon](https://playhorizon.dev): trời xanh sâu, mây trôi, bóng nắng, hoàng hôn vàng và nước trong màu
ngọc. Có năm bản, cùng một phong cách hình ảnh, từ máy yếu đến máy mạnh.

## Chọn bản nào

| Bản | Dành cho | Khác nhau ở đâu |
| --- | --- | --- |
| **Quiet Light Lite** | máy yếu, card tích hợp đời cũ | đủ trời, mây, bóng nắng, nước có sóng; không có tia nắng và quầng sáng |
| **Quiet Light** | laptop khá | thêm bóng càng xa càng mềm, góc khuất tối tự nhiên, mặt khối gồ ghề, nắng qua kính màu, nước trong thấy đáy, phản chiếu cảnh vật, tia nắng, quầng sáng |
| **Quiet Light Ultra** | card rời mạnh | thêm bóng mịn hơn, tia nắng dày trong sương, mỗi loại đèn một màu, ánh sáng dội từ tường và đất như ray tracing mà không cần card RT |
| **Quiet Light RT** | card có ray tracing | như Ultra, nhưng bóng nắng, phản chiếu và góc khuất được dò bằng tia |
| **Quiet Light Super Ultra** | RTX 40 series trở lên | như RT, ánh sáng dội được dò bằng phần cứng RT, đèn đuốc có bóng đổ, và kính, băng, kim loại, đá bóng, vũng nước soi được cảnh vật |

Chưa chắc thì chọn **Quiet Light**, thấy chậm thì đổi xuống **Lite**.

**Lưu ý cho bản Lite:** viền block sẽ răng cưa cho đến khi bạn bật **TAA** hoặc **FXAA** trong phần đồ họa của game. Hai mục này mặc
định đang tắt. Bốn bản còn lại tự làm mịn viền.

**Lưu ý cho bản RT và Super Ultra:** chọn gói xong phải **khởi động lại game** thì ray tracing mới bật. Card không có ray tracing thì
hai bản này trông như Ultra (riêng Super Ultra khi đó nước chỉ soi được những gì đang thấy trên màn hình).

**Bản Super Ultra chưa được chạy thử trên card RTX 40.** Nó được làm và kiểm tra trên laptop: hình đúng, nhưng laptop quá yếu để chơi. Nếu
máy bạn thấy chậm thì đổi xuống **RT**.

## Cài đặt

1. Tải file `.hshader` của bản bạn chọn ở [trang phát hành](https://github.com/tDn412/quiet-light/releases/latest).
2. Trong Horizon, mở **Options → Video Settings → Shaders → Open Pack Folder**.
3. Chép file `.hshader` vào thư mục vừa mở.
4. Vào **Shader Packs…**, chọn bản muốn dùng.

## Nếu máy chạy chậm

Thử lần lượt, mỗi lần một mục:

1. Giảm tỉ lệ độ phân giải của Horizon xuống 75%.
2. Đổi xuống bản thấp hơn một bậc.
3. **Water reflections** → tắt.
4. **Relief** → 0, rồi **Shadow distance** và **Shadow resolution** → giảm một nấc.
5. **Light shafts**, **Glow**, **Contact darkness** → 0.
6. **Shadows** → tắt. Hình khác đi nhiều nhất.

Muốn hình chạy đều, hãy giới hạn fps thấp hơn một chút so với mức máy đạt được.

## Các tùy chọn

Bản nào không có một tính năng thì không hiện mục đó.

### Ánh sáng và bóng (Light and shadows)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Shadows | bật | bóng từ mặt trời và mặt trăng |
| Mob shadows | bật | sinh vật và người chơi cũng có bóng |
| Shadow depth | 1.0 | bóng đậm cỡ nào; 0 là bóng nhạt như bản 1.0 |
| Shadow softness | 1.0 | độ nhòe của viền bóng |
| Shadow resolution | Lite 1024, bản thường 1536 (Ultra, RT: 2048; Super Ultra: 4096) | cao hơn thì bóng nét hơn nhưng chậm hơn |
| Shadow distance | Lite 48, bản thường 96, Ultra và RT 128, Super Ultra 192 | bóng hiện xa bao nhiêu block |
| Cloud shadows | bật | mây che nắng trên mặt đất |
| Relief | 1.0 | mặt khối ở gần gồ ghề theo hoa văn và bóng nắng; 0 là phẳng, nhẹ máy hơn (trừ Lite) |
| Nether and End | bật | ánh sáng, khói và bầu trời riêng cho Nether và The End; tắt là như Minecraft gốc |
| Light through stained glass | bật | nắng qua kính màu mang màu của kính (trừ Lite) |
| Lamp light | 1.0 | đuốc và đèn sáng cỡ nào |
| Coloured light | 0.8 | mức màu riêng của đèn; 0 là mọi đèn đều ấm như nhau |
| Wind | 1.0 | lá và cây cỏ đung đưa; 0 là đứng yên |
| Wet ground | bật | mưa làm đất sẫm lại và có vũng nước |

### Bầu trời (Sky)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Clouds | Quiet Light | mây mềm của gói, mây gốc của Minecraft, hoặc không mây |
| Cloud cover | 0.45 | trời nhiều hay ít mây |
| Stars | 1.0 | độ sáng của sao |
| Northern lights | 1.0 | cực quang: đêm ở vùng lạnh, và khắp nơi vào đêm không trăng; 0 là tắt |
| Rainbow | bật | cầu vồng phía đối diện mặt trời sau mưa |
| Sun size | 1.0 | mặt trời to hay nhỏ |
| Sunset colour | 1.0 | màu hoàng hôn đậm hay nhạt |
| Deep sky | 1.0 | độ xanh sâu trên đỉnh đầu |
| Haze | 1.0 | cảnh xa mờ vào màu trời nhanh hay chậm |
| Mist | 1.0 | sương trên đất thấp lúc sáng sớm, chiều tối và sau mưa |

### Nước (Water)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Waves | 1.0 | độ cao của sóng; 0 là nước phẳng của game gốc |
| Water clarity | 1.0 | nhìn sâu xuống nước được bao nhiêu |
| Water reflections | bật | mặt nước phản chiếu cảnh vật; khá nặng |

### Hiệu ứng (Effects)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Bounced light | 1.0 | ánh sáng dội từ tường, đất và mái nhà mạnh cỡ nào; 0 là tắt, nhẹ máy hơn (từ Ultra trở lên) |
| Shiny blocks | 1.0 | kính, băng, kim loại và đá bóng soi cảnh vật rõ cỡ nào; 0 là tắt, nhẹ máy hơn (Super Ultra) |
| Light shafts | 0.5 | tia nắng xuyên qua cây và cửa sổ |
| Glow | 0.4 | quầng sáng quanh đèn, dung nham |
| Contact darkness | 0.8 | tối nhẹ ở góc và chân vật (trừ Lite) |
| Sharpness | 0.4 | độ nét của hình (từ Ultra trở lên) |
| Smooth edges | bật | làm mịn răng cưa ở viền (bản thường) |

### Màu sắc (Colour)

| Tùy chọn | Mặc định | Tác dụng |
| --- | --- | --- |
| Exposure | 0 | sáng hoặc tối toàn hình |
| Temperature | 0 | kéo phải ấm hơn, kéo trái lạnh hơn |
| Contrast | 1.06 | độ tương phản; 1.0 là trung tính |
| Vibrance | 0.22 | làm tươi những màu nhạt |
| Saturation | 1.1 | độ đậm màu chung; muốn dịu hơn thì kéo về 1.0 |
| Vignette | 0 | làm tối thêm bốn góc (game đã có sẵn một lớp tối góc riêng) |

## Câu hỏi thường gặp

**Vì sao vừa đổi shader thì fps lên xuống?** Horizon tự thử hai cách vẽ rồi giữ cách nhanh hơn. Hãy đợi khoảng 10 giây.

**Vì sao có hồ không phản chiếu cảnh vật?** Tấm gương nước chỉ đúng với một độ cao. Ở Lite, nước chỉ phản chiếu bầu trời. Ở bản
thường, nước ở độ cao khác cũng vậy. Từ Ultra trở lên phản chiếu được cả ở đó.

**Vì sao đèn đặt trong nhà ở bản thường toàn màu vàng ấm?** Đọc màu của đèn đặt trong thế giới tốn sức máy, nên chỉ từ Ultra trở lên mới làm
việc này. Đèn cầm trên tay có màu riêng ở mọi bản.

**Vì sao cầm đuốc mà xung quanh vẫn tối?** Bật **Dynamic Lights** trong cài đặt của Horizon. Mục này mặc định đang tắt.

**Vì sao từ Ultra trở lên, vừa đặt hay phá block thì ánh sáng đổi từ từ?** Ánh sáng dội được tính dần qua nhiều khung hình, mất vài
giây để ổn định, máy chậm thì lâu hơn.

**Bản đèn màu `quiet_light_lamps` đâu rồi?** Ultra thay cho nó.

Tài liệu kỹ thuật bằng tiếng Anh: [cách hoạt động](HOW-IT-WORKS.md), [hiệu năng](PERFORMANCE.md),
[phát triển](DEVELOPING.md), [lịch sử thay đổi](../CHANGELOG.md).
