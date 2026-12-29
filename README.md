# TOEFL Prep • Poltekkes Tasikmalaya

**TOEFL Prep** adalah platform persiapan dan diagnostik TOEFL berbasis mobile & web (mendukung format adaptif dan pelaporan skor *band* `1.0–6.0`). Aplikasi ini menggabungkan *micro-drill* harian (Reading, Listening, Speaking, Writing), latihan **AI Speaking** dengan transkrip & evaluasi otomatis, serta sinkronisasi progres belajar.

## Mockup

![Mockup](mockup.jpeg)

## Fitur Utama

- **Home & Target Progress**: Pelacakan *Current Band* vs *Target Band*, progres belajar harian, dan rekomendasi latihan adaptif.
- **Adaptive Drills**: Latihan terstruktur per *section* (Reading, Listening, Speaking, Writing) dengan timer, umpan balik instan, dan *semi-offline cache*.
- **AI Speaking Practice**: Perekam suara dengan *live transcript*, analisis *pronunciation*, *coherence*, *lexical resource*, serta estimasi skor *band*.
- **Lab Sync**: Sinkronisasi progres dan integrasi dengan kelas/lab bahasa.

## Tech Stack

- **Frontend (`apps/mobile`)**: Flutter (Android, iOS, Web) dengan Riverpod, GoRouter, dan Dio.
- **Backend (`apps/api`)**: Dart (Shelf REST API), mendukung Docker multi-stage build.
- **Database & Storage**: MongoDB (dengan fallback *In-Memory* untuk pengembangan lokal) & S3-compatible Object Storage (S3 / Cloudflare R2 / MinIO).
- **AI Layer**: Integrasi Gemini / OpenAI / Groq untuk evaluasi *Speaking*.

## Struktur Direktori

```text
.
├── apps/
│   ├── api/          # Backend REST API (Dart + Shelf + Dockerfile)
│   └── mobile/       # Aplikasi Flutter (Android, iOS, Web)
├── docs/             # Dokumentasi kontrak API
├── scripts/          # Script seeding data awal (seed_mvp.dart)
└── mockup-toefly.jpeg
```

## Menjalankan Secara Lokal

### 1. Backend (`apps/api`)
```powershell
cd apps/api
cp .env.example .env
dart pub get
dart run bin/server.dart
```

### 2. Frontend (`apps/mobile`)
```powershell
cd apps/mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:4000/api/v1
```
*(Untuk emulator Android tanpa `--dart-define`, base URL otomatis mengarah ke `http://10.0.2.2:4000/api/v1`.)*
