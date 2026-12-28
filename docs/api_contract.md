# TOEFL — API Contract & MongoDB Data Schema

> **Produk:** TOEFL (Platform persiapan & diagnostik TOEFL adaptif, skala *band* `1.0–6.0`).  
> **Base URL:** `/api/v1`  
> **Format:** `application/json; charset=utf-8` | **Timestamp:** ISO-8601 UTC | **ID:** MongoDB `ObjectId` (string hex 24-karat di JSON).

---

## 1. Standar Response Envelope

Seluruh endpoint JSON mengembalikan struktur envelope seragam:

```json
{
  "data": {},
  "meta": {},
  "error": null
}
```

### Sukses (Single / List)

```json
{
  "data": [],
  "meta": {
    "page": 1,
    "limit": 20,
    "total": 60,
    "totalPages": 3
  },
  "error": null
}
```

### Error

```json
{
  "data": null,
  "meta": null,
  "error": {
    "code": "AI_QUOTA_EXCEEDED",
    "message": "AI diagnostic credits exhausted for this period.",
    "details": {
      "used": 25,
      "limit": 25,
      "resetAt": "2027-01-01T00:00:00Z"
    }
  }
}
```

### Kode Error & HTTP Status Standar

| HTTP Status | `error.code` | Keterangan |
| :--- | :--- | :--- |
| `400` | `VALIDATION_ERROR` | Payload / query tidak valid |
| `401` | `UNAUTHORIZED` | Token tidak ada / kedaluwarsa / kredensial salah |
| `403` | `FORBIDDEN` | Role tidak memiliki izin akses |
| `404` | `NOT_FOUND` | Resource tidak ditemukan |
| `409` | `CONFLICT` | Duplikasi data atau state bentrok |
| `429` | `AI_QUOTA_EXCEEDED` | Kuota `aiCredits` habis (AI Credit Guard) |
| `500` | `INTERNAL_ERROR` | Kesalahan internal server |

---

## 2. Autentikasi & RBAC

- **Header:** `Authorization: Bearer <accessToken>`
- **Role:** `student`, `lecturer`, `admin`
- **Skala Band:** `number` (`1.0` s.d. `6.0`, langkah `0.5` atau presisi desimal `0.1` untuk rata-rata analitik).

---

## 3. Skema 6 Koleksi MongoDB

### 3.1 `users`

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `name` | `string` | Nama lengkap |
| `email` | `string` | Unik, lowercase |
| `passwordHash` | `string` | Hash password (tidak pernah dikirim ke client) |
| `role` | `string` | `student` \| `lecturer` \| `admin` |
| `cohortId` | `ObjectId \| null` | Ref ke `cohorts._id` |
| `targetBand` | `number` | Target band (`1.0–6.0`) |
| `currentBand` | `number` | Estimasi band saat ini (`1.0–6.0`, default `0.0` jika belum ada) |
| `aiCredits` | `object` | `{ used: int, limit: int, resetAt: Date }` |
| `privacyConsent` | `object` | `{ voiceRetention: bool, campusAnalytics: bool, updatedAt: Date }` |
| `createdAt` | `Date` | Waktu pembuatan |

**Index:** `{ email: 1 }` (unique), `{ cohortId: 1, role: 1 }`.

### 3.2 `cohorts`

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `name` | `string` | Misal: `"Class TOEFL-A (MVP Pilot)"` |
| `institution` | `string` | Misal: `"UPT Bahasa"` |
| `semester` | `string` | Misal: `"2026/2027-1"` |
| `lecturerIds` | `ObjectId[]` | Daftar ref ke `users._id` (`role: lecturer`) |
| `seatLimit` | `int` | Batas mahasiswa dalam kohort |
| `defaultAiCreditLimit` | `int` | Kuota default AI credit per mahasiswa |
| `status` | `string` | `active` \| `archived` |
| `createdAt` | `Date` | Waktu pembuatan |

**Index:** `{ status: 1, institution: 1 }`.

### 3.3 `media_assets`

> MongoDB hanya menyimpan metadata & URL/key Object Storage (S3/R2/MinIO), bukan binary.

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `type` | `string` | `audio` \| `video` \| `image` |
| `storageKey` | `string` | Key unik di Object Storage |
| `cdnUrl` | `string` | URL publik/signed CDN |
| `durationSec` | `int \| null` | Durasi (untuk audio/video) |
| `sizeBytes` | `int` | Ukuran file dalam byte |
| `mimeType` | `string` | Misal: `audio/mpeg`, `image/png` |
| `checksum` | `string` | SHA-256 untuk validasi semi-offline cache |
| `uploadedBy` | `ObjectId` | Ref ke `users._id` |
| `createdAt` | `Date` | Waktu unggah |

**Index:** `{ storageKey: 1 }` (unique), `{ type: 1 }`.

### 3.4 `questions`

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `section` | `string` | `reading` \| `listening` \| `speaking` \| `writing` |
| `subSkill` | `string` | Misal: `complete_the_words`, `build_a_sentence`, `academic_lecture_summary`, `write_an_email` |
| `difficultyBand` | `number` | `1.0–6.0` |
| `prompt` | `string` | Instruksi/pertanyaan ringkas |
| `passage` | `string \| null` | Teks bacaan atau transkrip cadangan |
| `mediaAssetId` | `ObjectId \| null` | Ref ke `media_assets._id` |
| `options` | `array` | Daftar opsi `[{ id: string, label: string }]` (kosong untuk open-ended) |
| `correctAnswer` | `any` | String/array kunci jawaban (disembunyikan saat `GET /drills/:id` untuk mahasiswa) |
| `explanation` | `string` | Penjelasan ringkas untuk umpan balik instan |
| `rubricHint` | `string \| null` | Panduan rubrik untuk Speaking/Writing |
| `status` | `string` | `draft` \| `published` \| `archived` |
| `version` | `int` | Versi soal (increment saat update) |
| `updatedAt` | `Date` | Waktu pembaruan terakhir |

**Index:** `{ status: 1, section: 1, subSkill: 1 }`, `{ difficultyBand: 1 }`.

### 3.5 `drills`

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `title` | `string` | Judul paket drill |
| `type` | `string` | `micro_drill` \| `adaptive_warmup` \| `full_mock` |
| `section` | `string` | `reading` \| `listening` \| `speaking` \| `writing` \| `mixed` |
| `estimatedMinutes` | `int` | Estimasi durasi |
| `questionIds` | `ObjectId[]` | Daftar urutan ref ke `questions._id` |
| `isOfflineReady` | `bool` | Layak untuk unduhan mode semi-offline |
| `status` | `string` | `draft` \| `published` \| `archived` |
| `updatedAt` | `Date` | Waktu pembaruan terakhir |

**Index:** `{ status: 1, type: 1, section: 1 }`.

### 3.6 `attempts`

| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `_id` | `ObjectId` | Primary key |
| `userId` | `ObjectId` | Ref ke `users._id` |
| `cohortId` | `ObjectId \| null` | Ref ke `cohorts._id` |
| `drillId` | `ObjectId \| null` | Ref ke `drills._id` |
| `questionId` | `ObjectId` | Ref ke `questions._id` |
| `userResponse` | `any` | Jawaban teks / opsi yang dipilih |
| `isCorrect` | `bool \| null` | Untuk soal objektif (`null` untuk AI-graded) |
| `audioAssetId` | `ObjectId \| null` | Ref ke `media_assets._id` (rekaman speaking) |
| `transcript` | `string \| null` | Transkrip ASR |
| `aiEvaluation` | `object \| null` | `{ bandScore, pronunciation, coherence, lexicalResource, fillerCount, feedback }` |
| `lecturerOverride` | `object \| null` | `{ bandScore, note, by, updatedAt }` |
| `durationSec` | `int` | Waktu pengerjaan dalam detik |
| `createdAt` | `Date` | Waktu submit |

**Index:** `{ userId: 1, createdAt: -1 }`, `{ cohortId: 1, createdAt: -1 }`, `{ questionId: 1 }`.

---

## 4. Daftar Endpoint REST API

### 4.1 Auth & Profil

#### `GET /cohorts/public`
- **Auth:** Public
- **Response `200` (`data`):** Daftar cohort aktif beserta kapasitas kursi:
  ```json
  [
    {
      "id": "6650a1b2c3d4e5f600000010",
      "name": "Class TOEFL-A (MVP Pilot)",
      "institution": "UPT Bahasa Poltekkes Tasikmalaya",
      "semester": "2026/2027-1",
      "seatLimit": 50,
      "enrolledCount": 5,
      "availableSeats": 45
    }
  ]
  ```

#### `POST /auth/register`
- **Auth:** Public
- **Aturan:** Role otomatis dikunci `"student"`, domain email wajib mengandung kata `"poltekkes"`, dan kuota `seatLimit` cohort diperiksa.
- **Request Body:**
  ```json
  {
    "name": "Alya Putri",
    "email": "alya@poltekkes-tsm.ac.id",
    "password": "Password123!",
    "cohortId": "6650a1b2c3d4e5f600000010",
    "targetBand": 5.5,
    "privacyConsent": {
      "voiceRetention": true,
      "campusAnalytics": true
    }
  }
  ```
- **Response `201` (`data`):** Sama seperti `POST /auth/login` (`accessToken`, `expiresInSec`, `user`).

#### `POST /auth/login`
- **Auth:** Public
- **Request Body:**
  ```json
  {
    "email": "student1@campus.ac.id",
    "password": "string"
  }
  ```
- **Response `200` (`data`):**
  ```json
  {
    "accessToken": "eyJhbGciOi...",
    "expiresInSec": 86400,
    "user": {
      "id": "6650a1b2c3d4e5f600000001",
      "name": "Budi Santoso",
      "email": "student1@campus.ac.id",
      "role": "student",
      "cohortId": "6650a1b2c3d4e5f600000010"
    }
  }
  ```

#### `GET /me`
- **Auth:** `student` | `lecturer` | `admin`
- **Response `200` (`data`):**
  ```json
  {
    "id": "6650a1b2c3d4e5f600000001",
    "name": "Budi Santoso",
    "email": "student1@campus.ac.id",
    "role": "student",
    "cohort": {
      "id": "6650a1b2c3d4e5f600000010",
      "name": "Class TOEFL-A (MVP Pilot)",
      "institution": "UPT Bahasa"
    },
    "targetBand": 5.5,
    "currentBand": 4.2,
    "bandGap": 1.3,
    "studySummary": {
      "todayMinutes": 18,
      "totalHours": 14.5,
      "streakDays": 7
    },
    "aiCredits": {
      "used": 7,
      "limit": 25,
      "remaining": 18,
      "resetAt": "2027-01-01T00:00:00Z"
    },
    "privacyConsent": {
      "voiceRetention": true,
      "campusAnalytics": true
    }
  }
  ```

---

### 4.2 Drills & Attempts (Mahasiswa)

#### `GET /drills`
- **Auth:** `student` | `lecturer` | `admin`
- **Query Params:** `section` (`reading|listening|speaking|writing|mixed`), `type` (`micro_drill|adaptive_warmup|full_mock`), `offlineOnly` (`bool`), `page` (default `1`), `limit` (default `20`)
- **Response `200` (`data`):** Array ringkasan drill (`id`, `title`, `type`, `section`, `estimatedMinutes`, `questionCount`, `isOfflineReady`, `status`) + `meta` paginasi.

#### `GET /drills/:id`
- **Auth:** `student` | `lecturer` | `admin`
- **Response `200` (`data`):**
  ```json
  {
    "id": "6650a1b2c3d4e5f600000101",
    "title": "Adaptive TOEFL Warmup",
    "type": "adaptive_warmup",
    "section": "mixed",
    "estimatedMinutes": 5,
    "isOfflineReady": true,
    "questions": [
      {
        "id": "6650a1b2c3d4e5f600000201",
        "section": "reading",
        "subSkill": "complete_the_words",
        "difficultyBand": 4.5,
        "prompt": "Complete the missing words in the academic passage.",
        "passage": "Photosynthesis is the pro____ by which...",
        "media": null,
        "options": [
          { "id": "a", "label": "process" },
          { "id": "b", "label": "progress" }
        ],
        "rubricHint": null
      }
    ]
  }
  ```
  > Catatan: `correctAnswer` dan `explanation` tidak dikirim sebelum submit attempt (untuk menjaga integritas latihan), kecuali jika client meminta mode cache offline yang ditandatangani.

#### `POST /attempts`
- **Auth:** `student` | `lecturer` | `admin`
- **Request Body:**
  ```json
  {
    "drillId": "6650a1b2c3d4e5f600000101",
    "questionId": "6650a1b2c3d4e5f600000201",
    "userResponse": "a",
    "durationSec": 24
  }
  ```
- **Response `201` (`data`):**
  ```json
  {
    "attemptId": "6650a1b2c3d4e5f600000301",
    "isCorrect": true,
    "correctAnswer": "a",
    "explanation": "'Process' fits the definition of a biological mechanism.",
    "updatedCurrentBand": 4.3
  }
  ```

---

### 4.3 AI Speaking & Lab Sync

#### `POST /speak/diagnose` *(AI Credit Guard)*
- **Auth:** `student` | `lecturer` | `admin`
- **Aturan Guard:** Server **wajib** memeriksa & melakukan decrement atomik `aiCredits.used < aiCredits.limit` sebelum memanggil layanan ASR/LLM. Jika kuota habis, kembalikan `429 AI_QUOTA_EXCEEDED` tanpa memanggil AI.
- **Request Body:**
  ```json
  {
    "questionId": "6650a1b2c3d4e5f600000215",
    "drillId": "6650a1b2c3d4e5f600000103",
    "audioStorageKey": "speaking/2026/12/u001_17000000.m4a",
    "durationSec": 58
  }
  ```
- **Response `200` (`data`):**
  ```json
  {
    "attemptId": "6650a1b2c3d4e5f600000309",
    "transcript": "The professor explains how urban heat islands...",
    "aiEvaluation": {
      "bandScore": 4.5,
      "pronunciation": 82,
      "coherence": 78,
      "lexicalResource": 75,
      "fillerCount": 3,
      "feedback": "Good topic sentence; reduce pauses between supporting examples."
    },
    "aiCredits": {
      "used": 8,
      "limit": 25,
      "remaining": 17
    }
  }
  ```

#### `POST /lab-sync/handoff`
- **Auth:** `student` | `lecturer` | `admin`
- **Fungsi:** Sinkronisasi sesi Mobile ↔ Web/Desktop Lab (generate kode/token 6-karakter atau klaim kode dari perangkat lain).
- **Request Body (Generate):**
  ```json
  {
    "action": "create",
    "drillId": "6650a1b2c3d4e5f600000101",
    "mode": "full_mock"
  }
  ```
- **Request Body (Claim di Desktop/Lab):**
  ```json
  {
    "action": "claim",
    "code": "TFL842"
  }
  ```
- **Response `200` (`data`):**
  ```json
  {
    "code": "TFL842",
    "status": "active",
    "drillId": "6650a1b2c3d4e5f600000101",
    "mode": "full_mock",
    "expiresAt": "2026-12-28T05:15:00Z"
  }
  ```

---

### 4.4 Cohort Analytics

#### `GET /cohort/analytics`
- **Auth:** `student` (data pribadi + ringkasan kohort sendiri) | `lecturer` | `admin` (seluruh metrik kohort)
- **Query Params:** `cohortId` (opsional untuk `student`, default milik user), `days` (default `7`)
- **Response `200` (`data`):**
  ```json
  {
    "cohortId": "6650a1b2c3d4e5f600000010",
    "cohortName": "Class TOEFL-A (MVP Pilot)",
    "summary": {
      "activeStudents": 48,
      "averageBand": 4.4,
      "targetAchievedPercent": 31.2,
      "pendingAiReviews": 5
    },
    "skillBreakdown": {
      "reading": 4.6,
      "listening": 4.3,
      "speaking": 4.1,
      "writing": 4.4
    },
    "bandTrend": [
      { "date": "2026-12-22", "averageBand": 4.1 },
      { "date": "2026-12-28", "averageBand": 4.4 }
    ]
  }
  ```

---

### 4.5 Admin Bank Soal & Export

#### `GET /admin/questions`
- **Auth:** `lecturer` | `admin`
- **Query Params:** `section`, `subSkill`, `status` (`draft|published|archived`), `search`, `page` (default `1`), `limit` (default `20`)
- **Response `200` (`data`):** Array lengkap `questions` (termasuk `correctAnswer`, `explanation`, `version`, `updatedAt`) + `meta` paginasi.

#### `POST /admin/questions`
- **Auth:** `lecturer` | `admin`
- **Request Body:**
  ```json
  {
    "section": "writing",
    "subSkill": "write_an_email",
    "difficultyBand": 4.5,
    "prompt": "Write an email to your academic advisor requesting a lab extension.",
    "passage": null,
    "mediaAssetId": null,
    "options": [],
    "correctAnswer": null,
    "explanation": "Must state reason, new proposed date, and polite closing.",
    "rubricHint": "Clarity, academic tone, task completion.",
    "status": "published"
  }
  ```
- **Response `201` (`data`):** Objek `question` yang dibuat (`version: 1`).

#### `PATCH /admin/questions/:id`
- **Auth:** `lecturer` | `admin`
- **Request Body:** Partial fields dari `questions` (misal `prompt`, `difficultyBand`, `status`, `options`, `correctAnswer`, `explanation`).
- **Response `200` (`data`):** Objek `question` terbaru (`version` otomatis bertambah `+1`).

#### `DELETE /admin/questions/:id`
- **Auth:** `admin` | `lecturer`
- **Perilaku:** **Soft-delete** — mengubah `status` menjadi `"archived"` dan memperbarui `updatedAt`, sehingga riwayat `attempts` mahasiswa tetap valid.
- **Response `200` (`data`):**
  ```json
  {
    "id": "6650a1b2c3d4e5f600000201",
    "status": "archived",
    "updatedAt": "2026-12-28T05:05:00Z"
  }
  ```

#### `GET /admin/export`
- **Auth:** `lecturer` | `admin`
- **Query Params:** `cohortId` (wajib), `format` (`csv` | `pdf`, default `csv`), `from` (ISO date, opsional), `to` (ISO date, opsional)
- **Response `200`:**
  - Jika `format=csv`: `Content-Type: text/csv; charset=utf-8`, `Content-Disposition: attachment; filename="toefl-cohort-report.csv"`
  - Jika `format=pdf`: `Content-Type: application/pdf`, `Content-Disposition: attachment; filename="toefl-cohort-report.pdf"`
  - Jika gagal validasi (`400` / `403` / `404`): mengembalikan JSON envelope error standar.

#### `GET/POST/PATCH/DELETE /admin/users`
- **Auth:** `lecturer` (`GET`) | `admin` (`GET` / `POST` / `PATCH` / `DELETE`)
- Mengelola akun pengguna (`name`, `email`, `password`, `role`, `cohortId`, `targetBand`, `aiCreditLimit`, `resetAiCredits`). `DELETE` menolak penghapusan akun sendiri (`400`).

#### `GET/POST/PATCH/DELETE /admin/cohorts`
- **Auth:** `lecturer` (`GET`) | `admin` (`GET` / `POST` / `PATCH` / `DELETE`)
- Mengelola kelas/angkatan (`name`, `institution`, `semester`, `lecturerIds[]`, `seatLimit`, `defaultAiCreditLimit`, `status`). `DELETE` melakukan soft-delete (`status: "archived"`).

#### `GET/POST/PATCH/DELETE /admin/drills`
- **Auth:** `lecturer` | `admin`
- Mengelola paket latihan (`title`, `type`, `section`, `estimatedMinutes`, `questionIds[]`, `isOfflineReady`, `status`).

#### `GET/PATCH /admin/band-config`
- **Auth:** `lecturer` (`GET`) | `admin` (`GET` / `PATCH`)
- Mengelola referensi skala Band `1.0–6.0` (CEFR & deskripsi) serta bobot scoring (`objectiveStep`, `aiBlendWeight`).
