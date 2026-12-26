# BarangKu (SQL Server + Flutter)

Aplikasi **BarangKu: Daftar Barang Bersama** dengan database **SQL Server (`SQLEXPRESS`)** dan backend **Node.js**.

- **Akun Demo (langsung terisi otomatis di layar Masuk):** `angkasa@email.com` / `barangku123`
- **Kode Undangan Demo:** `x7k2p`
- **Koneksi Server:** Backend otomatis menjaga `adb reverse tcp:3000 tcp:3000` saat HP tersambung USB, dan aplikasi otomatis *fallback* ke IP Wi-Fi laptop atau emulator.

---

## 1. Jalankan Backend (Buka CMD 1)

Pastikan service **SQL Server (SQLEXPRESS)** aktif, lalu jalankan:

```cmd
cd /d "f:\Informatika S1\SMT 3\PemrogMobile\UAS\coba2\backend"
node src\server.js
```

> Biarkan jendela CMD ini tetap terbuka selama aplikasi dipakai.

---

## 2. Jalankan Aplikasi Flutter (Buka CMD 2)

Masuk dulu ke folder `mobile`:

```cmd
cd /d "f:\Informatika S1\SMT 3\PemrogMobile\UAS\coba2\mobile"
```

Pilih salah satu cara debug di bawah:

### A. Debug di HP Android (Kabel USB)
Pastikan **USB Debugging** di HP aktif, lalu jalankan:
```cmd
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" reverse tcp:3000 tcp:3000
flutter run
```

### B. Debug di Browser (Chrome / Edge)
```cmd
flutter run -d chrome
```

### C. Debug di Emulator Android
```cmd
flutter emulators --launch Small_Phone
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

---

## Perintah Tambahan (Jika Perlu)

- **Reset data demo ke awal:**
  ```cmd
  cd /d "f:\Informatika S1\SMT 3\PemrogMobile\UAS\coba2\backend"
  node src\seed.js --reset
  ```
- **Uji deep link undangan di HP / Emulator:**
  ```cmd
  "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" shell am start -a android.intent.action.VIEW -d "barangku://daftar/x7k2p"
  ```
