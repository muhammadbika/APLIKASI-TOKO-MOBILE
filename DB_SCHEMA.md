# DB_SCHEMA — Toko Andien (Cloud Firestore Spark Plan)

Gunakan **Firebase Spark Plan (100% gratis)**:
- `firebase_core`
- `firebase_auth` (**Anonymous Sign-In** otomatis di background saat startup, tanpa layar login)
- `cloud_firestore` (**offline persistence** aktif: `persistenceEnabled: true`, `CACHE_SIZE_UNLIMITED`)
- **Tanpa Firebase Storage** — foto produk dikompresi lokal menjadi thumbnail JPEG kecil (`<= 240×240`, kualitas awal `70`, target `<= 40 KB`) dan disimpan sebagai field `imageBase64` (`String?`) di dokumen `products`.

Semua nominal uang disimpan sebagai **`int` (Rupiah utuh, tanpa desimal)**. Semua timestamp disimpan sebagai **ISO-8601 String lokal perangkat** agar pengurutan dan pengelompokan tanggal konsisten baik saat offline maupun online.

Root path per toko (diisolasi per UID Anonymous Auth):
```text
stores/{uid}/
```

## 1. `stores/{uid}/products/{productId}`
| Field | Tipe | Keterangan |
|---|---|---|
| `name` | `String` | Nama barang |
| `sku` | `String?` | Opsional |
| `barcode` | `String?` | Opsional |
| `category` | `String` | `Sembako`, `Minuman`, `Jajanan`, dll |
| `unit` | `String` | Satuan (`pcs`, `kg`, `karung`, `btl`, `bks`) |
| `sell_price` | `int` | Harga jual (Rupiah utuh) |
| `cost_price` | `int?` | Harga modal per unit (boleh `null`) |
| `stock` | `int` | Stok saat ini (boleh negatif jika aturan `tanya` diizinkan) |
| `min_stock` | `int` | Batas peringatan stok menipis (default `5`) |
| `imageBase64` | `String?` | Thumbnail JPEG Base64 (`<= 240×240`, kualitas `~70`, target `<= 40 KB`) |
| `is_archived` | `bool` | `false` aktif, `true` arsip |
| `created_at` | `String` | ISO-8601 lokal |
| `updated_at` | `String` | ISO-8601 lokal |

## 2. `stores/{uid}/transactions/{transactionId}`
Item transaksi disimpan sebagai **array snapshot** di dalam dokumen transaksi agar riwayat & laporan lama tetap utuh meskipun master barang diubah atau diarsipkan, sekaligus hemat read Firestore (paket Spark).

| Field | Tipe | Keterangan |
|---|---|---|
| `code` | `String` | Format `#TRX-001`, `#TRX-002`, ... |
| `payment_method` | `String` | `tunai` atau `non_tunai` |
| `total` | `int` | Total nilai penjualan (Rp) |
| `amount_received` | `int` | Uang diterima |
| `change_amount` | `int` | Kembalian (`>= 0`) |
| `status` | `String` | `completed`, `edited`, `canceled` |
| `items` | `List<Map>` | Array snapshot item (`product_id`, `product_name`, `quantity`, `unit_price`, `unit_cost`, `subtotal`, `cost_price_missing`) |
| `note` | `String?` | Catatan opsional |
| `created_at` | `String` | ISO-8601 lokal |
| `edited_at` | `String?` | Terisi jika pernah diedit |
| `canceled_at` | `String?` | Terisi jika dibatalkan |

## 3. `stores/{uid}/cash_mutations/{mutationId}`
Untuk mutasi penjualan dari kasir, gunakan ID deterministik `sale_{transactionId}` agar `checkout`, `editTransaction`, dan `cancelTransaction` dapat membaca/mengubah/menghapus mutasi secara atomik di dalam `runTransaction` tanpa query koleksi.

| Field | Tipe | Keterangan |
|---|---|---|
| `transaction_id` | `String?` | Referensi ke `transactions/{id}` |
| `stock_log_id` | `String?` | Referensi ke `stock_logs/{id}` |
| `type` | `String` | `in` atau `out` |
| `kind` | `String` | `sale`, `manual_in`, `stock_purchase`, `operational`, `cash_correction` |
| `amount` | `int` | Nominal Rupiah bertanda (`+` untuk masuk, `-` untuk keluar) |
| `description` | `String` | Judul singkat (misal `Penjualan #TRX-001`, `Belanja stok: Beras`) |
| `source_fund` | `String` | `kas_warung` atau `uang_pribadi` |
| `created_at` | `String` | ISO-8601 lokal |

> Catatan: Hanya mutasi dengan `source_fund = 'kas_warung'` yang memengaruhi **Saldo Kas**.

## 4. `stores/{uid}/stock_logs/{logId}`
| Field | Tipe | Keterangan |
|---|---|---|
| `product_id` | `String?` | Referensi ke `products/{id}` |
| `transaction_id` | `String?` | Referensi opsional ke `transactions/{id}` |
| `type` | `String` | `stock_in`, `sale`, `sale_edit`, `sale_cancel`, `correction` |
| `quantity_change` | `int` | Perubahan stok (`+12`, `-2`, dll) |
| `stock_after` | `int` | Sisa stok setelah perubahan |
| `total_cost` | `int?` | Total biaya beli (khusus `stock_in`) |
| `reason` | `String` | Wajib untuk `correction` (`Selisih hitung`, `Rusak/bocor`, `Kedaluwarsa`, `Hilang`) |
| `created_at` | `String` | ISO-8601 lokal |

## 5. `stores/{uid}/settings/main` (Single Document)
- `store_name`: `String` (default `'Toko Andien'`)
- `store_address`: `String` (default `''`)
- `store_phone`: `String` (default `''`)
- `receipt_note`: `String` (default `'Terima kasih sudah berbelanja!'`)
- `opening_cash`: `int` (default `0`)
- `default_min_stock`: `int` (default `5`)
- `zero_stock_rule`: `String` (`'blokir'` | `'tanya'`, default `'blokir'`)
- `barcode_enabled`: `bool` (default `false`)
- `printer_enabled`: `bool` (default `false`)
- `record_stock_expense`: `bool` (default `true`)
- `trx_seq`: `int` (counter urut atomik untuk `#TRX-001`, `#TRX-002`, ...)
- `last_backup_at`: `String?`

## 6. `stores/{uid}/cart_draft/active` (Single Document)
Menyimpan draf keranjang sementara agar transaksi tidak hilang saat aplikasi ditutup paksa:
- `items`: `List<Map>` (array `CartLine`: `product_id`, `product_name`, `quantity`, `unit_price`, `unit_cost`)
- `updated_at`: `String` (ISO-8601 lokal)

## Aturan Transaksi Atomik (`runTransaction` + fallback `WriteBatch` offline)
1. **Checkout Kasir:** Increment `settings/main.trx_seq` → buat `transactions/{trxId}` (beserta array snapshot `items`) → kurangi `products/{id}.stock` → tambah `stock_logs` (`sale`) → buat `cash_mutations/sale_{trxId}` (`in`, `sale`, `+total`) → hapus `cart_draft/active`.
2. **Stok Masuk:** Tambah `products/{id}.stock` & opsional update `cost_price` → tambah `stock_logs` (`stock_in`) → jika `record_stock_expense == true` dan `source_fund == 'kas_warung'`, buat `cash_mutations` (`out`, `stock_purchase`, `-(qty * cost)`).
3. **Koreksi Stok:** Hitung selisih `physicalStock - stock` → update `products/{id}.stock` → tambah `stock_logs` (`correction`) dengan alasan wajib. **Tidak mengubah Saldo Kas.**
4. **Edit Transaksi:** Hitung `deltaQty` per barang → sesuaikan `products/{id}.stock` → tambah `stock_logs` (`sale_edit`) → update `transactions/{trxId}` (`items`, `total`, `change_amount`, `status='edited'`, `edited_at`) → update `cash_mutations/sale_{trxId}`.
5. **Batalkan Transaksi:** Update `transactions/{trxId}` (`status='canceled'`, `canceled_at`) → kembalikan semua `products/{id}.stock` → tambah `stock_logs` (`sale_cancel`) → hapus `cash_mutations/sale_{trxId}`.

## Aturan Keamanan Firestore (`firestore.rules`)
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /stores/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
  }
}
```
