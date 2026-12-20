# Dokumen Rencana & Laporan Pengujian Aplikasi Mobile (Mobile Testing)
## Aplikasi: **Ninabumi** (`com.bitforge.ninabumi`)
**Kelompok 13 — BitForge**  
**Aplikasi Referensi**: *SleepisolBio - AI Sleep & Care* (`com.leesolbrain.sleepisol.sleep`)  
**Konsep & Tema**: Terinspirasi dari senandung *nina bobo* dan ketenangan suasana bumi (*Nocturne Serenity*)

---

## 1. Ruang Lingkup & Fokus Pengujian

Sesuai ketentuan tugas mata kuliah **Mobile Testing**, strategi pengujian Ninabumi dirancang secara berlapis (*Testing Pyramid*: Unit Test, Persistence/Service Test, Widget UI Test, dan Device Integration/ADB Test) pada **3 Fokus Pengujian Utama**:

| No | Fokus Pengujian | Modul yang Diuji | File Pengujian Otomatis | Jumlah Test Case |
| :-: | :--- | :--- | :--- | :-: |
| **1** | **Penjadwalan Alarm Pintar** (*Smart Alarm Scheduling*) | `SmartAlarmLogic`, `AlarmSettings`, `AlarmState`, `WakeMissionType` | `test/smart_alarm_test.dart` | **15 TC** (`TC-ALARM-01` s/d `15`) |
| **2** | **Perekaman Siklus Tidur di Latar Belakang** (*Background Service Persistence*) | `Storage`, `SleepTaskHandler`, *Atomic JSON*, *CSV Append Flush*, *Crash/Gap Recovery* | `test/background_persistence_test.dart` | **8 TC** (`TC-BG-01` s/d `08`) |
| **3** | **Akurasi Laporan Metrik Istirahat** (*Sleep Metrics & 4-Pillar Score*) | `SleepAnalyzer`, `SleepReport`, `SleepScorePillars`, *Hypnogram* | `test/sleep_metrics_accuracy_test.dart` | **10 TC** (`TC-METRIC-01` s/d `10`) |
| **4** | **Interaksi Antarmuka Mobile & Misi Bangun** (*Mobile Widget & User Flow*) | `OnboardingScreen`, `HomeShell`, `DiaryScreen`, `AlarmScreen`, `AlarmRingScreen`, `ReportScreen` | `test/widget_test.dart` | **6 TC** (`TC-UI-01` s/d `06`) |
| **5** | **Integrasi End-to-End Perangkat Android** (*On-Device Integration Test*) | Alur penuh aplikasi pada perangkat/emulator Android | `integration_test/app_test.dart` | **1 E2E Flow** (`E2E-01`) |
| | **TOTAL SKENARIO OTOMATIS** | | | **40 Test Cases** |

---

## 2. Matriks Skenario Pengujian Otomatis (Test Case Matrix)

### A. Fokus Uji 1 — Penjadwalan Alarm Pintar (`test/smart_alarm_test.dart`)
| ID Test | Skenario Pengujian | Input / Kondisi | Ekspektasi Hasil |
| :--- | :--- | :--- | :--- |
| `TC-ALARM-01` | Jadwal alarm di hari yang sama | `now = 05:15`, target `07:00` | Dijadwalkan hari yang sama pukul `07:00` |
| `TC-ALARM-02` | Jadwal alarm lintas tengah malam | `now = 22:45`, target `06:30` | Dijadwalkan keesokan hari pukul `06:30` |
| `TC-ALARM-03` | *Boundary* waktu tepat sama dengan target | `now = 07:00`, target `07:00` | Tidak memicu instan; dijadwalkan besok `07:00` |
| `TC-ALARM-04` | Kalkulasi batas awal Jendela Bangun Pintar | Target `07:00`, window `0/20/30/45m` | `windowStart` presisi `07:00`, `06:40`, `06:30`, `06:15` |
| `TC-ALARM-05` | Rekomendasi jam tidur siklus 90 menit | Target bangun `07:00` (+15m latensi) | Menghasilkan `21:45` (6 siklus), `23:15` (5 siklus), `00:45` (4 siklus) |
| `TC-ALARM-06` | Proteksi di luar jendela bangun pintar | `06:39` (1m sebelum window 20m), gerak tinggi | `AlarmDecision.none` (alarm tidak bocor lebih awal) |
| `TC-ALARM-07` | Proteksi saat pengguna masih *Deep Sleep* | `06:45` (dalam window), aktivitas `[0.1, 0.2, 0.3]` | `AlarmDecision.none` (menunggu fase tidur ringan) |
| `TC-ALARM-08` | Pemicu *Smart Wake* pada *Light Sleep* | `06:40` (dalam window), rata-rata gerak `>= 1.5` | `AlarmDecision.smartWake` |
| `TC-ALARM-09` | Pemicu *Smart Wake* pada lonjakan gerak | `06:50`, terdapat *movement spike* `>= 8.0` | `AlarmDecision.smartWake` |
| `TC-ALARM-10` | Pencegahan *false positive* awal sesi | Sampel sensor `< 2` menit | `AlarmDecision.none` |
| `TC-ALARM-11` | Penonaktifan jendela saat mode *Snooze* | `windowMinutes = 0`, gerak tinggi sebelum target | `AlarmDecision.none` hingga tepat jam snooze |
| `TC-ALARM-12` | Jaminan *Hard Wake* anti-terlewat | `now >= target`, aktivitas `0.0` (*Deep Sleep*) | `AlarmDecision.hardWake` selalu terpicu |
| `TC-ALARM-13` | Pencegahan bunyi ganda (*Anti-Double-Fire*) | `AlarmState.fired()` pada target yang sama | `alreadyFired == true`, bertahan setelah serialisasi JSON |
| `TC-ALARM-14` | Persistensi 4 tipe *Wake-Up Mission* & Snooze | `none`, `math`, `memory`, `steps` | Seluruh atribut tersimpan & terpulihkan identik |
| `TC-ALARM-15` | Perhitungan sisa kesempatan tidur | `now = 23:00`, alarm `07:00` | `Duration(hours: 8)` (`480` menit) |

### B. Fokus Uji 2 — Perekaman Latar Belakang & Persistensi (`test/background_persistence_test.dart`)
| ID Test | Skenario Pengujian | Input / Kondisi | Ekspektasi Hasil |
| :--- | :--- | :--- | :--- |
| `TC-BG-01` | Pemulihan sesi aktif lintas *isolate* / *OS Restart* | Sesi `end == null`, `TaskStarter.system` | `Storage.activeSession()` memulihkan sesi & menambah `serviceRestarts` |
| `TC-BG-02` | *Append + Flush* sampel akselerometer per menit | Stream 120 sampel berurutan ke CSV | Seluruh sampel utuh di disk tanpa kehilangan urutan/presisi |
| `TC-BG-03` | Ketahanan terhadap korupsi baris CSV | Baris rusak akibat baterai habis mendadak | Parser melewati baris korup tanpa *crash* & memuat sampel valid |
| `TC-BG-04` | Ketahanan terhadap korupsi file JSON | File `profile.json` terpotong (*invalid JSON*) | Mengembalikan profil default secara aman tanpa *exception* |
| `TC-BG-05` | Toleransi celah rekaman (*OS Doze / Kill Gap*) | 30 menit sampel hilang di tengah 360 menit tidur | `coverage` terukur akurat (`91.7%`) & hipnogram tetap utuh 360 menit |
| `TC-BG-06` | Ekspor arsip Jurnal Tidur ke CSV | Sesi dengan `serviceRestarts` & `smartWake` | File CSV valid terbentuk lengkap dengan kolom telemetri |
| `TC-BG-07` | Penghapusan sesi bersih (*Clean Delete*) | `Storage.deleteSession(id)` | Metadata sesi & file CSV sampel sensor terhapus bersih |
| `TC-BG-08` | Penghapusan akun & data permanen (Play Store) | `Storage.clearAll()` | Seluruh direktori data pengguna dibersihkan permanen |

### C. Fokus Uji 3 — Akurasi Laporan Metrik Istirahat (`test/sleep_metrics_accuracy_test.dart`)
| ID Test | Skenario Pengujian | Input / Kondisi | Ekspektasi Hasil |
| :--- | :--- | :--- | :--- |
| `TC-METRIC-01` | Durasi tidur lintas tengah malam & dini hari | `22:45 -> 06:15` dan `01:10 -> 07:40` | Akurat `450` menit dan `390` menit |
| `TC-METRIC-02` | Deviasi jam tidur sirkadian lintas `00:00` | Target `23:50`, aktual `00:10` | Deviasi terhitung `20` menit (bukan `1420` menit) |
| `TC-METRIC-03` | *Weighted 5-point smoothing* (`1-2-4-2-1`) | Spike tunggal `[0.2, 0.2, 10.0, 0.2, 0.2]` | Teredam menjadi `4.12` (`< 8.0`), mencegah salah deteksi bangun |
| `TC-METRIC-04` | Deteksi *Sleep Onset Latency (SOL)* | 18 menit gelisah diikuti tidur tenang | Latensi terdeteksi akurat di rentang `17–20` menit |
| `TC-METRIC-05` | Aturan fisiologis *Deep Sleep* & *REM* | Deep `< 10m` & kandidat REM sebelum/sesudah `70m` | Deep pendek menjadi Light; REM hanya muncul `>= 70m` pasca-onset |
| `TC-METRIC-06` | Akurasi *Awakenings* & *WASO* | 2 periode terbangun di tengah malam | `awakenings == 2` dan `wasoMinutes` akurat |
| `TC-METRIC-07` | Invariansi matematis 7 skenario malam berbeda | Multi-seed durasi 5–9 jam | `Awake + Light + Deep + REM == TimeInBed`, `0 <= efisiensi <= 100%` |
| `TC-METRIC-08` | Laporan dari Entri Jurnal Tidur Manual | Input jam tidur, bintang `4/5`, gangguan `1x` | Skor 4 pilar & hipnogram terbentuk akurat (`>= 85` *Excellent*) |
| `TC-METRIC-09` | Klasifikasi kategori Skor Tidur PRD | Skor `90`, `78`, `62`, `40`, `0` | *Excellent*, *Good*, *Fair*, *Needs Attention*, *Belum Ada Data* |
| `TC-METRIC-10` | Penanganan sesi durasi `0` menit (*Edge Case*) | `start == end`, tanpa sampel | Bebas `NaN` / *Division by Zero*, skor `0` |

### D. Fokus Uji 4 — Pengujian Widget & Alur UI Mobile (`test/widget_test.dart`)
- **`TC-UI-01`**: Verifikasi layar Onboarding, *Medical Disclaimer*, dan masuk via *Coba sebagai Tamu*.
- **`TC-UI-02`**: Verifikasi navigasi kelima tab utama (*Beranda, Diary, Sounds, Insights, Profil*).
- **`TC-UI-03`**: Pengisian & penyimpanan *Jurnal Tidur Harian* -> verifikasi penambahan XP & tampilan *Konfirmasi Skor Pemulihan Harian*.
- **`TC-UI-04`**: Interaksi pengaturan *Alarm Pintar* (mengubah *Jendela Bangun Pintar* ke 30 menit & memilih misi *Pola Memori*).
- **`TC-UI-05`**: Simulasi layar dering **Misi 20 Langkah Kaki** hingga 20/20 langkah -> verifikasi alarm berhenti & pemberian reward `+25 XP`.
- **`TC-UI-06`**: Pengujian pembukaan grafik *Ritme Sirkadian 7 Hari* & *Komposisi Skor 4 Pilar* pada halaman *Insights*.

---

## 3. Prosedur Pengujian Manual & ADB di Perangkat Fisik Android

Untuk mendemonstrasikan ketahanan *Background Service* dan *Exact Alarm* saat presentasi/praktikum **Mobile Testing** pada perangkat Android fisik (atau Emulator):

### 1. Menjalankan Seluruh Suite Pengujian Otomatis
```powershell
# Menjalankan 39 Unit + Persistence + Metrics + Widget UI Tests
flutter test --reporter expanded

# Menjalankan End-to-End Integration Test di HP/Emulator Android yang terhubung
flutter test integration_test/app_test.dart
```

### 2. Pengujian Ketahanan Background Service terhadap *App Swipe / Process Kill* & *Doze Mode*
1. Instal APK rilis: `adb install -r build/app/outputs/flutter-apk/app-release.apk`
2. Buka **Ninabumi**, tekan **Rekam Siklus Tidur Malam Ini** di Beranda. Pastikan notifikasi *Foreground Service* `"🌙 Ninabumi sedang menjaga tidurmu"` muncul di panel notifikasi.
3. Tutup paksa UI aplikasi dari *Recent Apps* (*swipe away*). Verifikasi lewat ADB bahwa service `health` tetap hidup:
   ```powershell
   adb shell dumpsys activity services com.bitforge.ninabumi
   ```
4. Simulasikan perangkat masuk ke mode tidur dalam (**Android Doze Mode**):
   ```powershell
   adb shell dumpsys deviceidle force-idle
   ```
5. Setelah beberapa menit, kembalikan perangkat dari Doze (`adb shell dumpsys deviceidle unforce`), buka aplikasi, tekan **Saya sudah bangun**, lalu periksa bagian **Telemetri Layanan Latar & Alarm Pintar** di halaman Detail Skor untuk memverifikasi persentase **Cakupan Rekaman Latar Belakang (`coverage %`)** dan **Pemulihan Otomatis Service (`serviceRestarts`)**.

### 3. Pengujian Alarm Pintar & Wake-Up Mission
1. Buka menu **Pasang Alarm** -> pilih misi **Matematika**, **Pola Memori**, atau **20 Langkah**.
2. Tekan tombol **Uji Suara & Coba Misi** untuk menguji langsung interaktivitas misi anti-snooze, atau tekan **Jadwalkan Alarm Uji Sistem (1 Menit Lagi)** lalu kunci layar ponsel untuk menguji pemicu `AlarmManager` + `FullScreenIntent` di atas layar kunci (*Lock Screen*).
