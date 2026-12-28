# PRD — Toko Andien (Aplikasi Kasir Warung Offline)

## 1. Tujuan & Batasan
- **Produk:** Aplikasi kasir (POS) Android sederhana untuk pemilik warung.
- **Pengguna:** 1 pemilik, 1 HP Android. Tanpa login, tanpa akun, tanpa multi-user.
- **Konektivitas:** **100% offline**. Seluruh data disimpan lokal di perangkat (SQLite + file foto lokal).
- **Bahasa:** Bahasa Indonesia sederhana, label ringkas (1–3 kata bila memungkinkan).

## 2. Navigasi Utama
Bottom Navigation tetap (4 tab):
1. **Beranda** — Omzet hari ini, Saldo Kas, peringatan stok tipis/habis, pintasan Kasir & Stok Masuk, 3 transaksi terakhir, akses Riwayat & Laporan. Ikon gerigi ke Pengaturan.
2. **Kasir** — Grid foto produk 2 kolom, cari barang, filter kategori, kontrol `+`/`−` langsung di kartu, bar keranjang mengambang, lembar Pembayaran (Tunai/Non-tunai + grid nominal cepat 2×2 + kembalian), dan layar Sukses & Struk.
3. **Barang** — Daftar barang bergambar, filter (`Aktif`, `Menipis`, `Arsip`), tambah/edit barang, arsipkan (jangan hapus barang yang pernah terjual), **Stok Masuk**, dan **Koreksi Stok**.
4. **Keuangan** — Saldo Kas saat ini, ringkasan Masuk/Keluar, catat `+ Masuk` / `− Keluar` manual, pintasan Riwayat & Laporan, serta daftar mutasi kas per periode.

Layar pendukung: **Riwayat & Laporan** (tab terpisah), **Detail/Edit/Batal Transaksi**, **Pengaturan & Cadangan Data**, dan **Konfirmasi Pulihkan Data**.

## 3. Definisi Keuangan (WAJIB Dibedakan)
Jangan pernah menyebut **Omzet** sebagai **Keuntungan**.
- **Omzet:** Total nilai penjualan barang (status `!= Dibatalkan`), sebelum dikurangi modal atau pengeluaran.
- **Uang Masuk:** Penjualan aktif + pemasukan kas non-penjualan (misal modal tambahan).
- **Pengeluaran:** Seluruh uang keluar dari kas warung = **Belanja Stok** + **Biaya Operasional** (listrik, plastik, bensin, dll).
- **Saldo Kas:** `saldo_awal + uang_masuk - pengeluaran`.
- **Perkiraan Laba:** `omzet - modal_barang_terjual - biaya_operasional`. (Belanja stok yang belum terjual tidak memotong laba langsung.) Jika ada item terjual yang `cost_price` = `NULL`, tampilkan catatan pengingat `* Ada barang belum isi modal`.

## 4. Aturan Bisnis Penting
- **Stok Masuk terhubung ke Pengeluaran:** Saat menambah stok masuk, sediakan sakelar default **ON**: *"Catat Pengeluaran"*. Jika ON dan sumber dana = `Kas Warung`, otomatis buat mutasi kas `expense_stock` dalam **satu database transaction** agar tidak dicatat dua kali. Jika sumber dana = `Uang Pribadi`, stok bertambah tanpa mengurangi Saldo Kas.
- **Koreksi Stok:** Untuk opname fisik, barang rusak, kedaluwarsa, atau hilang. Wajib mencatat alasan. **Tidak mengubah Saldo Kas**.
- **Edit Transaksi Lama:** Ubah jumlah atau hapus item di transaksi lama. Wajib hitung selisih stok barang secara atomik, perbarui total & mutasi kas terkait, dan tandai status transaksi `edited` beserta `edited_at`.
- **Batalkan Transaksi Lama:** Tidak dihapus permanen. Ubah status menjadi `canceled`, kembalikan seluruh stok barang, dan keluarkan transaksi dari perhitungan Omzet, Uang Masuk, Saldo Kas, dan Laporan.
- **Arsip Barang:** Barang yang sudah pernah terjual hanya boleh diarsipkan (`is_archived = 1`), disembunyikan dari layar Kasir, tetapi riwayat transaksi & laporan tetap utuh.
- **Draf Keranjang:** Keranjang aktif disimpan otomatis ke penyimpanan lokal setiap ada perubahan. Jika aplikasi tertutup paksa / HP mati, saat dibuka kembali tampilkan pita *"Lanjutkan keranjang?"* (`Lanjutkan` / `Hapus`).
- **Aturan Stok 0 di Kasir:** Dikelola di Pengaturan dengan 2 opsi: `blokir` (default) atau `tanya` (izinkan setelah konfirmasi, tandai perlu koreksi stok).
- **Cadangan Data Offline (Backup & Restore):** Ekspor seluruh database ke 1 file `.json` lokal (disimpan/dibagikan via menu Android). Saat memulihkan data, tampilkan **pratinjau** (tanggal cadangan, jumlah barang, jumlah transaksi) dan wajib buat **cadangan darurat lokal** sebelum menimpa data yang ada.
- **Fitur Opsional (Tahap Akhir):** `Scan Barcode Kamera` dan `Cetak Struk Bluetooth` dikontrol lewat sakelar di Pengaturan.
