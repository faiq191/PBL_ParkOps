# ParkOps — QA Test Execution Report

**Proyek:** ParkOps: Car Parking Lot Availability Checker
**Kelompok 1 — D4 Teknik Informatika, Politeknik Negeri Malang**
**Tanggal eksekusi:** 10 Desember 2026
**Branch:** `qa/test-evidence` (tidak di-merge ke `development`)
**Environment:** Flutter Web (`flutter build web`) + Chrome 138, viewport iPhone 14 Pro Max 430×932 @3x

> Catatan untuk anggota yang mengisi tabel Pass/Fail di PDF:
> salin kolom **Status** apa adanya. Jangan mengubah `N/A (arsitektur)` menjadi Pass —
> test case tersebut mengasumsikan REST API yang tidak ada pada implementasi final.

## 1. Ringkasan

| Metrik | Hasil |
|---|---|
| Unit + widget test Flutter | **40 passed, 0 failed** (9 file) |
| Unit test modul ML (pytest) | **6 passed, 0 failed** |
| Test case manual yang sudah dieksekusi | 3 dari 13 (TC-UI-01, TC-UI-02, TC-UI-03) |
| Test case `N/A (arsitektur)` | 4 (TC-CAM-03, TC-ML-02, TC-ML-03, TC-ML-04) |
| Test case `Not Executed` (butuh worker YOLO) | 3 (TC-CAM-01, TC-CAM-02, TC-ML-01) |
| Test case `Pending (manual)` | 3 (TC-MOB-01, TC-MOB-02, TC-MOB-03) |

## 2. Tabel siap salin ke PDF

| TC ID | Status | Bukti | Catatan |
|---|---|---|---|
| TC-CAM-01 | Not Executed | — | Siklus capture hanya bisa diamati saat worker YOLO berjalan di laptop anggota (GPU + ADC Firestore). |
| TC-CAM-02 | Not Executed | — | Recovery stream butuh worker aktif; tidak dieksekusi pada sesi ini. |
| TC-CAM-03 | N/A (arsitektur) | — | Implementasi tidak punya HTTP upload endpoint. Worker menulis langsung ke Firestore (`main.py:387`), sehingga tidak ada respons 422/400 yang bisa diuji. |
| TC-ML-01 | Not Executed | — | Deteksi dijalankan worker di luar lingkungan uji ini. |
| TC-ML-02 | N/A (arsitektur) | — | Pipeline tidak menerima gambar dari luar; worker menarik frame sendiri dari CCTV. |
| TC-ML-03 | N/A (arsitektur) | — | Sama seperti TC-ML-02: tidak ada input gambar yang bisa disuntikkan. |
| TC-ML-04 | N/A (arsitektur) | — | Sama seperti TC-ML-02. |
| TC-MOB-01 | Pending (manual) | `docs/qa-evidence/` | Butuh perubahan count di backend saat app terbuka; dieksekusi manual oleh Faiq. |
| TC-MOB-02 | Pending (manual) | — | Pengukuran latensi end-to-end butuh worker aktif + stopwatch. |
| TC-MOB-03 | Pending (manual) | `fallback/TC-MOB-03_camera_sample.png` | Dieksekusi manual oleh Faiq. Bukti pendukung sudah ada: tanpa hasil worker app tidak blank/crash, tetap menampilkan angka fallback + banner "Showing sample data". Pemicunya di sesi ini mode guest, bukan pemutusan server. |
| TC-UI-01 | Pass (manual) | `TC-UI-01_home_live.png` | Homepage menampilkan 36 slot kosong, 13 kendaraan, "4/4 cameras reporting", dan `Latest update 13:28:14` dari data worker (sesi login aktif). |
| TC-UI-02 | Pass (manual) | `TC-UI-02_camera_live.png` | Tab Camera menampilkan frame CCTV live (Kusatsu Onsen Free Parking - Gunma) dengan detection overlay aktif, 22 available / 4 occupied / 26 bay, `UPDATED 13:34:59`. |
| TC-UI-03 | Pass (manual) | `TC-UI-03_map_live.png` | Map menampilkan blok bay hijau (Available) / abu (Occupied): 22 / 4 / 26 — identik dengan tab Camera pada timestamp yang sama (`13:34:59`), jadi konsistensi lintas-halaman terbukti. |

## 3. Cakupan otomatis (bukti)

| Berkas | Isi |
|---|---|
| `test/auth_validators_test.dart` | validasi email, password, konfirmasi password |
| `test/parking_notification_content_test.dart` | isi notifikasi harian dari data zona |
| `test/parking_notification_repeat_test.dart` | jadwal notifikasi berulang |
| `test/camera_inference_result_model_test.dart` | pemetaan dokumen Firestore → model |
| `test/camera_feed_test.dart` | daftar kamera unik dan valid |
| `test/settings_page_test.dart` | preferensi overlay kamera & tema tersimpan |
| `test/theme_provider_test.dart` | mode gelap/terang |
| `test/parkops_app_bar_test.dart` | menu profil, mode guest, gating login |
| `test/widget_test.dart` | bottom navigation: label tab, perpindahan rute, guard tab aktif |

Output: `docs/qa-evidence/TC-TEST_flutter.png` dan `TC-TEST_pytest.png`.

## 4. Temuan penting (bahan diskusi presentasi)

1. **Mode guest tidak bisa membaca Firestore.** Security rules menolak request tanpa auth
   (diverifikasi: REST `GET /v1/projects/pblparkopsfaiq/...` → `403 PERMISSION_DENIED`).
   Akibatnya app menampilkan banner **"Showing sample data until the ML worker reports"**
   walau worker sedang hidup. Data live hanya muncul setelah login.
2. **Worker YOLO bukan REST API.** Semua test case yang mengasumsikan endpoint HTTP
   (TC-CAM-03, TC-ML-02/03/04) di-*re-scope* menjadi `N/A (arsitektur)`, bukan `Fail`.
3. **Degradasi anggun terbukti.** Saat tidak ada hasil worker, app tetap menampilkan angka
   sample + label status, tidak blank/crash — relevan dengan TC-MOB-03.
4. **Bug yang ditemukan & diperbaiki saat QA:**
   - `test/widget_test.dart` masih template counter `flutter create` (tidak relevan) → diganti test bottom navigation.
   - `test/settings_page_test.dart` gagal karena `ParkOpsAppBar` kini butuh `profileProvider` (perubahan guest-gating) → ditambah override provider.
   - `test/parking_notification_content_test.dart` memakai fixture `lot1` yang sudah tidak ada; zona kini = kamera → fixture diganti.
5. **Catatan environment:** venv `cloud-inference` di mesin uji rusak (tanpa `Scripts/`),
   sehingga 4 berkas test Python yang mengimpor `main.py` tidak bisa dikoleksi.
   Yang berjalan: 6 test pada modul murni (`detection_logic`, `frame_enhancement`).

## 5. Reproduksi

```powershell
flutter test                      # 40 passed
flutter test --coverage           # coverage/lcov.info
py -m pytest cloud-inference/tests/test_detection_logic.py cloud-inference/tests/test_frame_enhancement.py -v
flutter build web
dart run tool/serve_web.dart      # http://localhost:5555
```