# AGENTS.md — Aturan Kerja AI Agent (Toko Andien)

Baca `PRD.md`, `DB_SCHEMA.md`, dan `TASKS.md` sebelum menulis atau mengubah kode.

## Prinsip Utama
1. **Firebase Spark 100% Gratis & Offline-First:**
   - Gunakan hanya `firebase_core`, `firebase_auth` (**Anonymous Sign-In** otomatis di background tanpa layar login), dan `cloud_firestore` dengan **offline persistence** aktif (`persistenceEnabled: true`).
   - **Dilarang** menambahkan `firebase_storage`, fitur berbayar Blaze Plan, Cloud Functions, atau layanan analytics berbayar.
   - Semua data diisolasi di bawah path `stores/{uid}/` sesuai UID Anonymous Auth.
   - Foto produk dikompresi lokal menjadi thumbnail JPEG kecil (`<= 240×240`, kualitas `~70`, target `<= 40 KB`) dan disimpan sebagai `imageBase64` di dokumen `products`.
2. **Bahasa & Gaya UI:** Semua teks antarmuka dalam **Bahasa Indonesia sederhana**. Utamakan **visual-first & minim teks**: foto produk, ikon jelas, label 1–3 kata, angka nominal besar (`tabularFigures`). Jangan tulis paragraf penjelas panjang di dalam layar aplikasi.
3. **Palet Warna Tetap:**
   - Primary: `#1B4332` | Primary Dark: `#012D1D`
   - Background: `#FAF6EE` | Surface: `#FFFFFF` | Border: `#E8E1D5`
   - Accent: `#E07A2F` (untuk Bayar, Stok Masuk, pengeluaran normal)
   - Warning: `#C0392B` (khusus stok habis, batal transaksi, validasi gagal)
4. **Ergonomi Mobile:** Target sentuh tombol minimal `48dp`. Hindari teks/chip terpotong pada layar sempit `320dp–360dp` (gunakan grid 2×2 untuk nominal cepat, `FittedBox` untuk angka Saldo Kas agar selalu 1 baris, dan bottom padding ekstra di list ber-FAB).
5. **Integritas Data & Uang:**
   - Simpan nominal uang sebagai `int` Rupiah utuh (bukan `double`).
   - Bedakan tegas **Omzet**, **Uang Masuk**, **Pengeluaran**, **Saldo Kas**, dan **Perkiraan Laba**. Jangan menyebut omzet sebagai keuntungan.
   - Semua aksi yang mengubah lebih dari 1 dokumen (`checkout`, `stockIn` + pengeluaran, `correctStock`, `editTransaction`, `cancelTransaction`) **wajib** memakai Firestore `runTransaction` atau `WriteBatch` atomik (dengan fallback `WriteBatch` saat offline agar tetap berfungsi tanpa sinyal).
   - Jangan menghapus permanen barang yang sudah pernah terjual (gunakan arsip `is_archived: true`) atau transaksi (gunakan status `canceled`).
6. **Cara Bekerja:**
   - Kerjakan hanya tahap yang diminta di `TASKS.md`; jangan merombak fitur yang sudah selesai tanpa diminta.
   - Gunakan `flutter analyze` dan `flutter test` setelah perubahan besar untuk memastikan nol error/warning penting.
   - Jangan pernah menonaktifkan validasi atau menghapus test yang sudah lulus.
