# QGram • Quantum-Resistant Telegram-Grade Messenger

تطبيق مراسلة متكامل مستوحى من **تلجرام** بكل تفاصيله الدقيقة في الـ **UI/UX** والخوارزميات والباك-إند، مبني بـ **Flutter 3.50** (آيفون + أندرويد + ويب + Windows + macOS + Linux) + باك-إند **Go 1.24** مع **4 أنظمة تشفير حقيقية** بينهم تشفير **ما بعد الكوانتم (NIST FIPS 203 ML-KEM-768 & ML-KEM-1024)**.

---

## 1. أنظمة التشفير الأربعة (4-Tier Cryptography Engine)

مُنفذة فعلياً ومُختبرة في **Go 1.24** (`backend/internal/crypto`) باستخدام `crypto/mlkem` القياسي، **ومباشرة داخل Flutter/Dart** (`app/lib/crypto/qgram_crypto.dart`) باستخدام `pqcrypto` و `cryptography`:

| المستوى | الاسم | تبادل المفاتيح | التشفير المتماثل / الخصائص | مقاوم للكوانتم؟ |
| --- | --- | --- | --- | :---: |
| **Tier 1** | **Cloud Transport (MTProto-style)** | Session Auth Key (256-bit) | `AES-256-GCM` + `HMAC-SHA256` | لا (سحابي) |
| **Tier 2** | **Secret E2EE (Double Ratchet)** | `X25519` ECDH | `AES-256-GCM` + HKDF Ratchet | لا |
| **Tier 3** | **Post-Quantum Hybrid (PQXDH)** | **`FIPS 203 ML-KEM-768` + `X25519`** | `ChaCha20-Poly1305` + إعادة تغليف كمي دورية (PQ Epoch) | **نعم (NIST-3)** |
| **Tier 4** | **Phantom Vault Cascade** | **`FIPS 203 ML-KEM-1024` + `X25519`** | **Dual Cascade `AES-256-GCM ∘ ChaCha20-Poly1305`** + حشو `Power-of-Two Padding` لإخفاء طول الرسائل + تدمير تلقائي بعد القراءة | **نعم (NIST-5)** |

### لماذا التشفير الهجين (Hybrid PQ)?
يجمع بين سر X25519 الكلاسيكي وسر **ML-KEM (Kyber)** الكمي عبر `HKDF-SHA256` مع `transcript binding` لحماية المحادثات من هجمات **"خزّن الآن وفكّ لاحقاً" (Harvest-Now-Decrypt-Later)** التي حذرت منها شركات التقنية والذكاء الاصطناعي وNIST.

---

## 2. تفاصيل تلجرام والـ UI الساحر
- **4 ثيمات جاهزة:** `Obsidian Aurora` • `Midnight Glass` • `Cyber Quantum` • `Pearl Day`
- **خلفية أورورا متحركة** مع نقشة هندسية دقيقة (`CustomPainter`) + **Glassmorphism** (`BackdropFilter`)
- **تخطيط متجاوب لكل المنصات:** 3-Pane Split View على الويب والديسكتوب + تنقل سلس على الموبايل
- **دعم فوري للعربية RTL والإنجليزية LTR**
- **Stories Rail** بحلقات مضيئة + **Story Viewer** بشريط تقدم تفاعلي
- **Folder Tabs** (الكل / كوانتم / شخصي / جروبات / قنوات / بوتات) بعدادات غير المقروء
- **Message Bubbles** مخصصة مع:
  - **Swipe-to-Reply**
  - **Quick Reactions** قابلة للنقر والتبديل
  - **Voice Waveform Player** تفاعلي مع تغيير السرعة (`1x / 1.5x / 2x`)
  - **Circular Video Notes**
  - **Pinned Messages Banner** و **Read Ticks** و **Burn Timers**
  - **Crypto Badge** على كل رسالة يفتح **مفتش الغلاف المشفّر (Envelope Inspector)**
- **Crypto Lab Dialog:** تغيير مستوى التشفير لكل شات + **4x4 Visual Safety Grid** + **Live Benchmark** يقارن Go 1.24 و Dart PQ على الهواء!
- **In-App Voice/Video Call Overlay** بحلقات صوتية نابضة ورموز تحقق إيموجي (4-Emoji Key Verification)
- **Bot تفاعلي (`QGram Crypto Bot`):** اكتب `/bench` أو `/pq` أو `/cascade` أو `/keys` أو `/status`

---

## 3. خوارزميات الباك-إند (`backend/`)
- **`internal/crypto/`**: محرك التشفير الرباعي + Double Ratchet مع PQ Epochs + Unit Tests
- **`internal/sync/`**: سجل تحديثات بأسلوب MTProto (`PTS` / `SEQ`) مع `GET /api/updates/difference?pts=...` لتعافي فجوات الاتصال (Gap Recovery)
- **`internal/media/`**: رفع ملفات مجزّأ (Chunked Resumable Uploads) مع إزالة التكرار عبر `SHA-256`
- **`internal/hub/`**: بوابة **WebSocket** لحظية للرسائل، التفاعلات، مؤشرات الكتابة، وإشارات المكالمات (WebRTC Signaling)
- **`internal/store/`**: تخزين ذري دائم (`snapshot.json`) + بحث شامل عبر المحادثات والرسائل

---

## 4. التشغيل والبناء لكل المنصات

### تشغيل الباك-إند (Go 1.24)
```bash
cd backend
go test -v ./...
go run ./cmd/server
# http://localhost:8080  |  WebSocket: ws://localhost:8080/ws
```

### تشغيل/بناء Flutter
```bash
cd app
flutter pub get
flutter test

# ويب
flutter run -d chrome
flutter build web --release

# أندرويد
flutter build apk --release

# لينكس ديسكتوب
flutter build linux --release

# آيفون / ماك (على جهاز macOS أو عبر GitHub Actions / Codemagic)
flutter build ios --release
flutter build macos --release

# ويندوز (على جهاز Windows أو عبر GitHub Actions)
flutter build windows --release
```

### تشغيل الكل عبر Docker Compose
```bash
docker compose up -d
```
