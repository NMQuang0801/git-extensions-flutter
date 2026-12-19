# Build & cài đặt trên macOS

> **Không build được từ Windows.** Flutter macOS cần Mac + Xcode.
> Máy bạn đang là Windows → dùng **GitHub Actions** (khuyên dùng) hoặc build trên Mac.

## Telegram sau khi build

CI gửi tin nhắn Telegram kèm link tải + file zip.

Thêm **Repository secrets** (không commit token vào git):

1. GitHub repo → **Settings** → **Secrets and variables** → **Actions**
2. `TELEGRAM_BOT_TOKEN` = token bot
3. `TELEGRAM_CHAT_ID` = `-1004406444186`

Bot phải được thêm vào group/channel đó và có quyền gửi tin.

Link tải rolling:

- macOS: `https://github.com/NMQuang0801/git-extensions-flutter/releases/download/ci-macos-latest/<zip>`
- Windows: `https://github.com/NMQuang0801/git-extensions-flutter/releases/download/ci-windows-latest/GitExtensions-Windows.zip`

## Cách 1 — GitHub Actions (không cần Mac)

1. Push repo lên GitHub.
2. Vào **Actions** → workflow **macOS release build** → **Run workflow**.
3. Khi xong, mở job → **Artifacts** → tải `GitExtensions-macOS`.
4. Trên Mac: giải nén → kéo `Git Extensions.app` vào **Applications**.
5. Lần đầu mở: chuột phải app → **Open** (vì bản chưa ký Apple Developer).

Tag `v1.0.0` cũng kích hoạt build và gắn file vào GitHub Release.

### Lỗi: `The job was not acquired by Runner of type hosted…`

GitHub **không còn / không cấp kịp** máy ảo macOS (hay gặp với account free). Đây **không phải** lỗi code.

- Đợi vài giờ rồi **Re-run** / Run workflow lại.
- Xem [githubstatus.com](https://www.githubstatus.com/) mục Actions.
- Tạm dùng workflow **Windows release build** (runner Windows thường lấy ngay) để test trên PC.
- Cách chắc nhất: build trên máy Mac bằng `./tool/build_macos.sh`.

## Cách 2 — Build trên máy Mac

Yêu cầu: macOS, Xcode (App Store), Flutter stable, `git`.

```bash
cd git-extensions-flutter
flutter doctor   # macOS toolchain phải OK
chmod +x tool/build_macos.sh
./tool/build_macos.sh
```

Kết quả:

- `build/macos/Build/Products/Release/Git Extensions.app`
- `dist/GitExtensions-macOS-v*.zip`

Cài: giải nén zip → kéo app vào `/Applications`.

DMG (tuỳ chọn):

```bash
brew install create-dmg
./tool/build_macos.sh
```

## Lưu ý

- App **tắt App Sandbox** để gọi `git` CLI và mở mọi repo.
- Cần `git` trên PATH của Mac (`xcode-select --install` hoặc Homebrew).
- Chưa notarize/sign → Gatekeeper cảnh báo; dùng Right-click → Open, hoặc ký bằng Apple Developer account sau.
