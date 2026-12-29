# TOEFL Prep — Masterplan Pengembangan (Antigravity)

> **Catatan Kepatuhan & Posisi Produk:**
> **TOEFL Prep** adalah platform persiapan dan diagnostik TOEFL *aligned* dengan standar terbaru (adaptif, tipe soal *Complete the Words*, *Build a Sentence*, *Write an Email*, dan pelaporan *band* 1.0–6.0).

## 1. Tujuan, Konteks & Arsitektur Ringkas

* **Target Utama:** Mahasiswa & **UPT Bahasa** (pilot 1 kelas/batch 30–100 mahasiswa → skala lisensi semester).

* **Pendekatan Hybrid:**

  * **Mobile (Flutter — Android/iOS):** *Micro-drill* harian (3–7 menit), *AI Speaking/Writing practice*, *semi-offline cache*, dan pelacak *Target Band Gap*.

  * **Web/Desktop Lab (Flutter Web / Admin Portal):** *Full Mock Mode* (ergonomi *typing* & layar lebar) serta **Lab & Cohort Dashboard** untuk dosen/admin UPT Bahasa.

* **Tech Stack Utama:**

  * **Frontend:** Flutter (Single codebase Mobile + Web Lab/Admin) dengan *Clean Architecture* berbasis fitur (*Feature-First*).

  * **State Management & Routing:** Riverpod + GoRouter.

  * **Backend API:** Dart - monorepo.

  * **Database:** **MongoDB** (Atlas / Self-hosted) dengan validasi skema JSON & indeks terstruktur.

  * **Asset Storage (Scalable):** Object Storage kompatibel S3 (Cloudflare R2 / AWS S3 / MinIO) + CDN untuk audio/video/gambar. MongoDB **hanya menyimpan metadata & URL/key aset**, bukan *binary* besar.

  * **AI Layer:** Service terpisah untuk ASR (*Speech-to-Text*), LLM *Scoring/Diagnostics*, dengan sistem **Credit/Quota Guard** agar biaya AI terkendali.

## 2. Pemetaan UI & Fitur (Berbasis Mockup Final TOEFL Prep)

Semua halaman wajib mengacu pada bahasa desain `mockup` TOEFL Prep (bersih, biru-ungu akademik, tipografi tegas, kartu putih ber-shadow halus, *anti-overtext*).

### A. Navigasi Mobile (Bottom Bar — 5 Tab)

1. **Home (`/home`)**

   * Sapaan singkat + **Target Band** vs *Current Band* (misal `5.5` vs `4.2`).

   * Kartu **Target Progress:** *Band Gap* (misal `+1.3 to Target`), menit belajar hari ini, dan total jam.

   * Kartu unggulan **Adaptive TOEFL Warmup** (CTA: *Continue*).

   * Daftar **Next Up** (maksimal 2–3 kartu aktif: *Complete the Words*, *Academic Listening*, dll.) — hindari daftar panjang yang menumpuk.

2. **Drills (`/drills`)**

   * Daftar modul adaptif per *section*: Reading, Listening, Speaking, Writing.

   * Layar **Drill Runner** (adaptasi dari *Vocabulary & Grammar Drill*): indikator progres (`7 / 15`), *timer* (`01:24`), prompt ringkas (*Complete the Words / Build a Sentence*), opsi jawaban, dan kartu umpan balik instan + alasan singkat mengapa benar/salah.

3. **Speak (`/speak`)**

   * **AI Speaking Practice:** prompt akademik + *timer* ketat (`60s`), *waveform recorder*, tombol mic, **Live AI Transcript**.

   * **Diagnostic Sheet (Band 1.0–6.0):** *Pronunciation %*, *Coherence*, *Lexical Resource*, *Pause/Filler map*, dan *Estimated Band*.

   * Indikator sisa **AI Diagnostic Credits** (misal `18 / 25 left`).

4. **Lab Sync (`/lab-sync`)**

   * Sinkronisasi sesi dari HP ke komputer lab/web (*session handoff* dengan kode singkat / QR / akun).

   * Pengaturan unduhan **Mode Semi-Offline** (paket Reading/Listening/Flashcard).

   * Status *Full Mock Mode* (siap lanjut di desktop).

5. **Cohort / Profile (`/cohort`)**

   * **Performance Analytics:** grafik tren *Band* (1.0–6.0), *Skill Breakdown* (Reading, Listening, Speaking, Writing), *7-Day Study Streak*.

   * Status **UPT Bahasa Campus License** & sisa kuota AI.

   * Pengaturan privasi (retensi rekaman suara & persetujuan analitik kampus).

### B. Navigasi Web/Desktop (Lab & Cohort Dashboard — Sidebar)

* **Overview:** Metrik ringkas (`Active Students`, `Average Band`, `Target Achieved %`, `Pending AI Reviews`), *Cohort Progress Tracker*, dan *Quick Actions* (**Export CSV/PDF**).

* **Student Cohorts:** Manajemen kelas/batch (misal `Class TOEFL-A`), tambah *seat*, atur kuota AI per mahasiswa.

* **Micro-Drills & Question Bank (Admin CRUD):** Tambah, edit, arsipkan, dan *publish* soal + unggah aset audio/video ke Object Storage.

* **Full Mock Lab:** Pengaturan paket simulasi berdurasi penuh & *proctoring* ringan.

* **AI Diagnostics:** Kalibrasi dosen atas hasil AI (dosen bisa melihat transkrip/audio & memberi catatan/override nilai).

* **Export & Reports:** Unduh CSV/PDF progres per angkatan/kelas untuk evaluasi semester.

* **Settings:** Role & izin (Admin/Dosen/Mahasiswa), konfigurasi *rate limit* & retensi data.

## 3. Arsitektur Data MongoDB (Scalable & MVP-Ready)

Pisahkan data **konten (bank soal & aset)** dari data **transaksi (attempt & progres)** agar mudah di-*scale* dan di-*cache* di perangkat *mobile*.

### Koleksi Utama

1. **`users`**

   * `_id`, `name`, `email`, `role` (`student` | `lecturer` | `admin`), `cohortId`, `targetBand` (1.0–6.0), `aiCredits: { used, limit, resetAt }`, `privacyConsent`, `createdAt`.

2. **`cohorts`**

   * `_id`, `name`, `institution` (UPT Bahasa), `semester`, `lecturerIds[]`, `seatLimit`, `defaultAiCreditLimit`, `status`.

3. **`media_assets`** *(Scalable Asset Registry)*

   * `_id`, `type` (`audio` | `video` | `image`), `storageKey`, `cdnUrl`, `durationSec`, `sizeBytes`, `mimeType`, `checksum` (untuk *offline cache sync*), `uploadedBy`, `createdAt`.

4. **`questions`** *(Bank Soal Dinamis)*

   * `_id`, `section` (`reading` | `listening` | `speaking` | `writing`), `subSkill` (misal `complete_the_words`, `build_a_sentence`, `lecture_summary`, `write_an_email`), `difficultyBand` (1.0–6.0), `prompt`, `passage`, `mediaAssetId` (nullable ref ke `media_assets`), `options[]`, `correctAnswer`, `explanation`, `rubricHint`, `status` (`draft` | `published` | `archived`), `version`, `updatedAt`.

5. **`drills`** *(Paket Latihan / Mock)*

   * `_id`, `title`, `type` (`micro_drill` | `adaptive_warmup` | `full_mock`), `section`, `estimatedMinutes`, `questionIds[]`, `isOfflineReady`, `status`.

6. **`attempts`** *(Riwayat & Diagnostik)*

   * `_id`, `userId`, `cohortId`, `drillId`, `questionId`, `userResponse`, `audioAssetId` (optional), `transcript`, `aiEvaluation: { bandScore, pronunciation, coherence, lexicalResource, fillerCount, feedback }`, `lecturerOverride: { bandScore, note, by }`, `durationSec`, `createdAt`.

## 4. Strategi Seed Data MVP & Admin CRUD

Pada **Fase MVP**, sistem harus langsung berjalan penuh menggunakan *seed data* yang realistis (bukan teks *lorem ipsum*), namun **100% dapat diubah, dihapus, dan ditambah oleh Admin** lewat UI Dashboard maupun *script* migrasi.

### Struktur Seed Data (`scripts/seed_mvp.js` / `seed.json`)

* **1 UPT Bahasa Cohort:** `Class TOEFL-A (MVP Pilot)` dengan 5 akun mahasiswa dummy, 1 akun dosen, 1 akun admin.

* **12–20 Soal Awal per Section (Total \~60 Soal)** yang mencakup format baru:

  * *Reading:* `complete_the_words`, inferensi paragraf akademik.

  * *Listening:* *lecture snippet* (dengan *placeholder* `cdnUrl` audio MVP & transkrip cadangan jika audio gagal muat).

  * *Speaking:* `academic_lecture_summary` (60 detik) + contoh *transcript* & skor diagnostik mockup.

  * *Writing:* `build_a_sentence`, `write_an_email` + rubrik singkat.

* **3 Paket Drill Siap Pakai:** `Adaptive TOEFL Warmup (5 min)`, `Complete the Words (6 min)`, `Academic Listening Snippet (8 min)`.

* **Aturan CRUD Admin:**

  * Gunakan *idempotent upsert* pada *seed script* agar menjalankan ulang seed tidak menduplikasi data.

  * Semua entitas bank soal memakai *soft-delete* (`status: archived`) agar riwayat nilai mahasiswa pada `attempts` tetap valid dan tidak rusak.

## 5. Instruksi Multi-Agent untuk Antigravity

Gunakan pembagian peran **6 Agent** di bawah ini secara berurutan. Setiap agent memiliki batas tanggung jawab tegas agar tidak ada kode tumpang tindih, komponen ganda, atau teks UI yang berlebihan.

### Aturan Global (Wajib Dipatuhi Semua Agent)

* **Anti-Duplikasi (DRY):** Sebelum membuat widget, model, atau endpoint baru, **cek folder `core/` atau `shared/`**. Dilarang membuat variasi tombol, kartu, atau *progress bar* baru jika komponen dasar sudah ada.

* **Anti-Overtext UI:** Setiap kartu di layar *mobile* maksimal memuat **1 judul pendek + 1 baris meta + 1 CTA/angka**. Penjelasan panjang hanya boleh berada di dalam *bottom sheet* atau halaman detail setelah pengguna menekan kartu.

* **Design Token Tunggal:** Warna, tipografi, radius sudut, dan spacing wajib diambil dari `lib/core/theme/app_tokens.dart` (mengacu pada mockup TOEFL Prep).

### Definisi Peran Agent

#### 1. `Architect_Agent` (Orkestrator & Kontrak)

* **Tugas:** Menjaga struktur folder *Feature-First*, skema API (OpenAPI/JSON), skema MongoDB, dan validasi *contract* antara Frontend & Backend.

* **Output:** `api_contract.md`, skema database, dan *checklist* dependensi antar fitur.

* **Larangan:** Tidak menulis UI widget secara langsung.

#### 2. `DB_Seed_Agent` (MongoDB & Scalable Assets)

* **Tugas:** Membangun skema koleksi MongoDB, indeks performa, layanan *signed URL* untuk upload/download S3/R2, serta *script* **seed data MVP** yang idempoten.

* **Output:** Model database, indeks, utilitas upload media, dan `seed_mvp` untuk soal, *cohort*, serta aset mockup.

* **Larangan:** Tidak menyimpan file audio/video mentah di dalam dokumen MongoDB.

#### 3. `Backend_API_Agent` (REST API & AI Guard)

* **Tugas:** Membuat endpoint CRUD Admin (Bank Soal, Cohort, Media), endpoint Drill/Attempt Mahasiswa, ekspor CSV/PDF kohort, serta *middleware* **AI Credit/Quota Guard** (validasi & potong kuota sebelum panggil LLM/ASR).

* **Output:** Route API terautentikasi (RBAC: `student`, `lecturer`, `admin`) + unit test inti.

* **Larangan:** Tidak memanggil AI berbayar tanpa memeriksa sisa `aiCredits`.

#### 4. `UI_DesignSystem_Agent` (Shared Flutter Components)

* **Tugas:** Menerjemahkan mockup final TOEFL Prep menjadi token & widget *reusable* di `lib/core/theme/` dan `lib/shared/widgets/` (contoh: `BandBadge`, `MetricCard`, `PrimaryCtaButton`, `AudioWaveformPlayer`, `SkillProgressBar`, `CompactHeader`).

* **Output:** Pustaka komponen UI yang responsif untuk *mobile* & *web dashboard*.

* **Larangan:** Tidak memasukkan logika bisnis atau panggilan API ke dalam *shared widget*.

#### 5. `Flutter_Feature_Agent` (Mobile & Web Lab)

* **Tugas:** Merakit 5 tab *mobile* (`Home`, `Drills`, `Speak`, `Lab Sync`, `Cohort`) dan *Web Cohort Dashboard* (termasuk CRUD Admin bank soal & ekspor laporan) hanya dengan menyusun komponen dari `UI_DesignSystem_Agent` dan memanggil *repository* API.

* **Output:** Layar fungsional, *semi-offline cache* (Hive/Drift) untuk paket drill, dan manajemen state Riverpod.

* **Larangan:** Dilarang *hardcode* warna/font atau membuat *widget* kembar di luar `shared/`.

#### 6. `QA_Review_Agent` (Kualitas & Konsistensi)

* **Tugas:** Memeriksa hasil setiap *sprint*: kesesuaian terhadap mockup, **cek duplikasi widget/kode**, audit teks agar tetap ringkas (*anti-overtext*), uji alur RBAC Admin vs Mahasiswa, serta uji batas kuota AI.

* **Output:** Daftar temuan terprioritas (Blocker / Minor) untuk diperbaiki sebelum merge.

## 6. Urutan Eksekusi (Roadmap MVP Cepat)

1. **Fase 0 — Fondasi (Hari 1–3):** `Architect_Agent` + `UI_DesignSystem_Agent` mengunci token tema, navigasi, dan *API contract*.

2. **Fase 1 — Database & Seed (Hari 4–6):** `DB_Seed_Agent` + `Backend_API_Agent` menyiapkan MongoDB, *seed data* MVP (\~60 soal + aset mockup), serta CRUD Admin.

3. **Fase 2 — Inti Mobile (Hari 7–14):** `Flutter_Feature_Agent` merakit `Home`, `Drills` (*Drill Runner*), `Speak` (UI + mockup *transcript* / AI endpoint), dan `Performance Analytics`.

4. **Fase 3 — Lab Sync & Cohort Dashboard (Hari 15–21):** Integrasi Web/Desktop *Cohort Progress Tracker*, CRUD Admin penuh, *Export CSV/PDF*, dan *semi-offline cache*.

5. **Fase 4 — QA & Pilot Ready (Hari 22–25):** `QA_Review_Agent` melakukan audit UX (*anti-overtext*), keamanan data rekaman, dan uji beban kuota AI.