# Modbus Poll Mobile (Flutter + Kotlin USB Serial)

Aplikasi Android **Modbus RTU & Modbus TCP Master/Client** berbasis Flutter dengan UX, fleksibilitas tabel, dan fitur debugging ala **Modbus Poll**.

## Versi Toolchain & Dependency

| Komponen | Versi | Catatan |
|---|---|---|
| **Flutter SDK** | `3.50.3` (stable) | Channel stable terbaru |
| **Dart SDK** | `3.14.3` | Bundled dengan Flutter 3.50.x |
| **Gradle Wrapper** | `9.6.0` | `gradle-9.6.0-bin.zip` |
| **Android Gradle Plugin (AGP)** | `9.5.0` | Kotlin DSL (`*.gradle.kts`) |
| **Kotlin Gradle Plugin** | `2.3.0` | Kompatibel AGP 9.x (`android.builtInKotlin=false` untuk plugin Flutter) |
| **JDK** | `17` (LTS) | Disyaratkan oleh Gradle 9.x / AGP 9.x |
| **`compileSdk` / `targetSdk`** | `36` | Android 16 API Level |
| **`minSdk`** | `24` | Android 7.0+ (kompatibel perangkat lapangan) |
| **`usb-serial-for-android`** | `3.12.0` (JitPack) | Native Kotlin bridge (`Prolific/ATEN`, `FTDI`, `CP210x`, `CH340`, `CDC/ACM`) |
| **`flutter_riverpod`** | `^3.5.0` | Modern `Notifier` / `NotifierProvider` API |
| **`shared_preferences`** | `^2.5.2` | Simpan/muat workspace JSON lokal |
| **`path_provider`** | `^2.1.5` | Scoped storage CSV & traffic log `.txt` |
| **`share_plus`** | `^13.3.1` | Share sheet Android terbaru |
| **`wakelock_plus`** | `^1.8.1` | Layar tetap menyala saat polling aktif |
| **`intl`** | `^0.20.3` | Format timestamp |
| **`flutter_lints`** | `^6.0.0` | Aturan analisis ketat |

## Build APK Otomatis di GitHub Actions

Proyek ini sudah dilengkapi workflow [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml).

1. Push repo ini ke GitHub (branch `main` atau `master`).
2. Buka tab **Actions** → pilih workflow **Build Android APK** (berjalan otomatis saat push, atau klik **Run workflow** secara manual).
3. Setelah selesai, unduh artifact **`radzio-modbus-master-apk`** (`app-release.apk`) lalu install di HP Android Anda.
4. Jika Anda push tag versi (misalnya `v1.0.0`), APK otomatis dilampirkan ke halaman **GitHub Releases**.

## Perintah Verifikasi (di mesin dengan Flutter SDK + Android SDK)

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## Uji Coba di Lapangan dengan ATEN USB-to-RS232

1. Sambungkan **HP Android (USB-C) → Adapter USB-C ke USB-A (OTG) → ATEN USB-to-RS232 (PL2303)**.
2. Pastikan kabel RS232 (`TX`/`RX`/`GND`) terhubung ke slave Modbus atau konverter RS232-to-RS485 jika perangkat target RS485.
3. Buka aplikasi → ketuk ikon **USB** → pilih **RTU USB Serial** → tekan **Scan**.
4. Periksa VID/PID (umumnya ATEN `0x0557:0x2008` atau Prolific `0x067B:*`) dan driver `ProlificSerialDriver`.
5. Tekan **Izinkan** pada dialog izin USB Android, atur Baud Rate/Data Bits/Parity/Stop Bits sesuai slave, lalu tekan **Connect**.
6. Gunakan tombol **Read Once** untuk uji cepat, atau **Start Poll** untuk polling kontinu sambil memantau frame mentah di **Traffic Monitor**.
# radzioModbusMasterAndroid
# radzioModbusMasterAndroid
