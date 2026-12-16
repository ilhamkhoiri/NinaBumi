# Ninabumi — AI Sleep & Earth Serenity Companion 🌙🌿

**Kelompok 13 - BitForge**  
Terinspirasi dari **SleepisolBio - AI Sleep & Care**, lembutnya senandung *nina bobo*, dan ketenangan suasana bumi dengan bahasa desain **Nocturne Serenity** (*Atmospheric Dark-Mode Minimalism & Luminous Glassmorphism*).

---

## 🎯 Fokus Pengujian (Mobile Testing)

1. **Penjadwalan Alarm Pintar (*Smart Alarm Scheduling*)**
   - Kalkulasi otomatis waktu bangun lintas tengah malam & saran waktu tidur berbasis siklus 90 menit (`SmartAlarmLogic`).
   - Evaluasi **Jendela Bangun Pintar** (10/20/30/45 menit sebelum target): membangunkan pengguna lebih awal hanya ketika sensor akselerometer mendeteksi fase **Tidur Ringan** (`mean activity >= 1.5` atau lonjakan gerak), serta menjamin alarm keras (*hard wake* via Android `AlarmManager.setAlarmClock`) tepat pada jam target meski perangkat dalam mode Doze.
   - Dilengkapi **3 Misi Bangun Pagi Anti-Snooze**:
     - **Matematika Santai** (3 soal aritmetika aktivasi lobus frontal).
     - **Pola Memori 3×3** (3 ronde urutan cahaya bumi).
     - **Misi 20 Langkah Kaki** (deteksi langkah fisik menggunakan sensor akselerometer anti-kocok).

2. **Perekaman Siklus Tidur di Latar Belakang (*Background Service Persistence*)**
   - Berjalan di isolate terpisah menggunakan Android Foreground Service bertipe `health` (`flutter_foreground_task`) dengan `stopWithTask="false"`, `allowWakeLock: true`, `autoRunOnBoot: true`, dan `allowAutoRestart: true`.
   - Setiap menit mengakumulasi magnitudo akselerometer dan menulis sampel secara *append + flush* langsung ke penyimpanan lokal (`samples/<sessionId>.csv`), serta menggunakan penulisan JSON atomik (`.tmp` → `rename`) agar bebas korupsi data jika proses dihentikan paksa oleh OS.
   - Melacak jumlah pemulihan service oleh sistem (`serviceRestarts`) dan persentase cakupan rekaman (`coverage %`) pada layar detail sesi.

3. **Akurasi Laporan Metrik Istirahat (*Sleep Metrics & 4-Pillar Score*)**
   - Analisis aktigrafi deterministik (`SleepAnalyzer`): *weighted 5-point smoothing* (`1-2-4-2-1`), deteksi *Sleep Onset Latency*, demosi kandidat tidur nyenyak pendek, deteksi fase REM (`>= 70` menit pasca-onset), kalkulasi *Total Sleep Time (TST)*, *Wake After Sleep Onset (WASO)*, efisiensi tidur, dan visualisasi **Hipnogram**.
   - **Komposisi Skor 4 Pilar PRD**: Durasi Tidur (40%), Konsistensi Jadwal Sirkadian (25%), Kualitas Subjektif Jurnal Pagi (20%), dan Minim Gangguan (15%).

---

## 🚀 Panduan Build & Deploy ke Google Play Store

Proyek ini telah dikonfigurasi siap rilis ke **Google Play Console**:
- **Application ID**: `com.bitforge.ninabumi`
- **Target SDK**: Android 15 (API 35) | **Min SDK**: Android 7.0 (API 24)
- **Adaptive Launcher Icon**: Bulan sabit *Warm Cream* & horizon daun bumi *Mint* di atas langit *Nocturne Midnight* (`mipmap-anydpi-v26/ic_launcher.xml`).
- **Release Signing**: Dikonfigurasi di `android/app/build.gradle.kts` membaca `android/key.properties` & `android/app/upload-keystore.jks` disertai aturan R8/ProGuard (`android/app/proguard-rules.pro`).
- **Kepatuhan Kebijakan Play Store**:
  - Menggunakan izin yang sesuai kebijakan (`FOREGROUND_SERVICE_HEALTH`, `SCHEDULE_EXACT_ALARM`, tanpa izin sensitif berlebih).
  - Menyertakan **Disclaimer Non-Medis / Wellness** di Onboarding, Laporan Insights, Detail Skor, dan Profil.
  - Menyertakan **Kebijakan Privasi On-Device** serta fitur **Ekspor CSV** dan **Hapus Akun & Data Permanen** di halaman Profil.

### Perintah Pengujian & Build Rilis

```powershell
# 1. Jalankan analisis statis & seluruh unit test (13 skenario fokus pengujian)
flutter analyze
flutter test

# 2. Build Android App Bundle (.aab) untuk diunggah ke Google Play Console
flutter build appbundle --release

# 3. Build APK Release untuk instalasi & pengujian langsung di perangkat fisik
flutter build apk --release
```

Hasil build akan tersedia di:
- **Play Store App Bundle (AAB)**: `build/app/outputs/bundle/release/app-release.aab`
- **APK Rilis**: `build/app/outputs/flutter-apk/app-release.apk`

> **Catatan Penting Keamanan Keystore**: Untuk distribusi produksi jangka panjang di akun Google Play Developer Anda sendiri, simpan cadangan `android/app/upload-keystore.jks` dan `android/key.properties` di tempat aman (atau ganti dengan keystore produksi milik tim Anda sebelum unggahan pertama ke Google Play App Signing).
