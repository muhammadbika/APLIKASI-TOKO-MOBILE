# TASKS — Rencana Implementasi Toko Andien

Kerjakan **1 tahap per prompt**, uji di emulator/HP Android, lalu `git commit` sebelum lanjut ke tahap berikutnya.

- [x] **Tahap 1 — Fondasi, Tema & Navigasi**
  - Setup struktur folder `lib/` (`core/`, `data/`, `providers/`, `screens/`, `widgets/`).
  - Terapkan `AppTheme` sesuai palet: Primary `#1B4332`, Primary Dark `#012D1D`, Background `#FAF6EE`, Surface `#FFFFFF`, Border `#E8E1D5`, Accent `#E07A2F`, Warning `#C0392B`.
  - Buat shell aplikasi dengan 4 tab Bottom Navigation: `Beranda`, `Kasir`, `Barang`, `Keuangan`.

- [x] **Tahap 2 — Migrasi Database ke Firebase Spark (Cloud Firestore & Auth Anonim)**
  - Inisialisasi Firebase di `main.dart` memakai `DefaultFirebaseOptions.currentPlatform` + Anonymous Sign-In otomatis di background (`stores/{uid}/`), tanpa layar login.
  - Aktifkan offline persistence Cloud Firestore (`persistenceEnabled: true`, `CACHE_SIZE_UNLIMITED`).
  - Implementasikan skema `DB_SCHEMA.md`: `products`, `transactions` (array snapshot `items`), `cash_mutations`, `stock_logs`, `settings/main`, dan `cart_draft/active`.
  - Buat helper format Rupiah (`Rp 12.500`) & tanggal/jam Indonesia.
  - Buat repository CRUD + transaksi atomik (`runTransaction` / `WriteBatch` offline fallback) untuk `checkout`, `stockIn`, `correctStock`, `editTransaction`, `cancelTransaction`.
  - Tambahkan penyimpanan otomatis `cart_draft/active` dan hapus dependency `sqflite`.

- [x] **Tahap 3 — Barang, Stok Masuk & Koreksi Stok**
  - Layar **Barang**: pencarian, chip filter (`Aktif`, `Menipis`, `Arsip`), thumbnail foto produk dari `imageBase64` (`Image.memory` + fallback ikon), padding bawah ekstra agar FAB tidak menutupi item terakhir.
  - Layar **Tambah / Edit Barang**: kompresi foto produk lokal ke JPEG thumbnail (`<= 240×240`, kualitas `~70`, target `<= 40 KB`) sebagai `imageBase64` (tanpa Firebase Storage), harga modal opsional, arsipkan/pulihkan.
  - Layar **Stok Masuk**: tombol jumlah besar, total beli, info modal/unit, sakelar *Catat Pengeluaran* (default ON), pilihan `Kas Warung` / `Uang Pribadi`.
  - Tab **Koreksi Stok**: stok fisik + alasan wajib (tidak mengubah Saldo Kas).

- [x] **Tahap 4 — Kasir, Pembayaran & Struk**
  - Layar **Kasir**: grid foto produk 2 kolom, lencana stok di sudut gambar, stepper langsung di kartu, bar keranjang mengambang, pita *"Lanjutkan keranjang?"* jika ada `cart_draft/active`.
  - Layar **Pembayaran**: ringkasan item & total, pilih `Tunai`/`Non-tunai`, grid nominal cepat **2×2** (*Uang Pas*, *Rp 20.000*, *Rp 50.000*, *Rp 100.000*), kotak Kembalian besar.
  - Layar **Sukses & Struk**: pratinjau struk identitas toko, tombol `Salin Struk`, `Cetak` (placeholder), dan `Transaksi Baru`.

- [x] **Tahap 5 — Keuangan, Riwayat & Laporan**
  - Layar **Keuangan**: Saldo Kas, kartu `Masuk`/`Keluar`, modal `+ Masuk` & `− Keluar` manual, daftar mutasi berikon kategori, filter periode.
  - Layar **Riwayat**: cari `#TRX` atau nama barang, lencana status (`Selesai`, `Diedit`, `Dibatalkan`).
  - Layar **Detail / Edit / Batal Transaksi**: ubah jumlah item & dialog konfirmasi pembatalan yang sinkron otomatis ke stok dan laporan.
  - Layar **Laporan**: periode `Harian` / `Bulanan`, pisahkan `Omzet`, `Uang Masuk`, `Pengeluaran` (*Belanja Stok* vs *Operasional*), `Saldo Kas`, dan `Perkiraan Laba`, tombol `Salin Ringkasan`.

- [x] **Tahap 6 — Pengaturan & Cadangan Offline (.json)**
  - Form Identitas Toko, batas stok menipis default, aturan stok `0` (`Blokir`/`Tanya`), sakelar fitur opsional.
  - Ekspor seluruh data `stores/{uid}/` ke file `.json` lokal (+ share sheet Android).
  - Pulihkan data dari file `.json` dengan layar **pratinjau** + **cadangan darurat otomatis** sebelum menimpa data.

- [ ] **Tahap 7 — Fitur Tambahan Opsional (Setelah Inti Stabil)**
  - [x] Scan barcode kamera (aktif hanya jika sakelar ON).
  - [x] Status printer thermal Bluetooth (aktif hanya jika sakelar ON).
  - [x] Polish UI, animasi lokal, izin kamera, dan label Android.
  - [ ] Uji di HP layar kecil (≤360dp) dan mode pesawat (offline persistence).
  - [ ] Build APK release.
