# Pembacaan tabel Daqaiqut Tafawut — pembulatan bertingkat (Des 2026)

Versi aplikasi: **1.0.19+20**. Sumber aturan: alfin (proyek Tashil Excel/Python/Dart,
file `Tashil_Hisab_Awal_Bulan_Fix_PETA_ALUR_v4_41.xlsx`, paket `tashil_awal_bulan_v1.1.2`).

## Masalah
`_lookupTafawut` membaca tabel dengan buruj & derajat wasath matahari baris 10
apa adanya (`floor`), menit & detik diabaikan.

## Aturan yang benar
1. Jika detik 30 ke atas (>= 30), menit + 1.
2. Jika menit hasil langkah 1 30 ke atas (>= 30), derajat + 1.
3. Buruj tidak berubah.

(Koreksi alfin 6 Des 2026: "30 ke atas", bukan "di atas 30". Versi awal
memakai > 30.)
4. Buruj & derajat hasilnya dipakai membaca tabel (derajat boleh 30).

| Buruj | Derajat | Menit | Detik | Dibaca |
|---|---|---|---|---|
| 5 | 7 | 32 | 32 | buruj 5, derajat 8 |
| 5 | 7 | 30 | 32 | buruj 5, derajat 8 |
| 5 | 7 | 30 | 29 | buruj 5, derajat 8 |
| 5 | 7 | 29 | 30 | buruj 5, derajat 8 |
| 5 | 7 | 29 | 29 | buruj 5, derajat 7 |

Basis pembacaan = baris 10 (wasath matahari [buruj, derajat, menit, detik]),
**bukan** wasath_syams setelah dhamimah.

## Perubahan kode
- `lib/services/hisab_tashilul_amtsilah_service.dart`:
  `HisabTashilulAmtsilahService.derajatBacaTafawut(derajat, menit, detik)` (baru) dan
  `_lookupTafawut(row10WsMatahari)` memakai derajat baca itu.
- **Isi tabel** `dakaik_tafawut` di `assets/data/tashilul/data_tabel.json` disalin
  ulang dari Excel v4_41 (`Data!BP6:CB36`):
  - baris derajat **30** ditambahkan (sebelumnya tidak ada):
    `[-1, -4, 2, 6, 2, -8, -16, -14, -1, 11, 14, 7]`;
  - **kesalahan tanda** diperbaiki: buruj 7, derajat 23–26 di aset lama `+15`,
    di Excel `-15`. Ini memengaruhi hisab yang wasath mataharinya jatuh di sana
    (koreksi tafawut 30 menit tafawut berbeda arah).
  - Baris lain (0–22, 27–29) sudah sama dengan Excel.

## Uji
- `test/hisab_tashilul_amtsilah_service_test.dart`, grup "Derajat baca tabel
  Daqaiqut Tafawut": contoh di atas + derajat 29 → 30.
- Uji contoh kitab yang sudah ada tetap lulus; uji isi tabel (baris 30 & buruj 7 derajat 23–26); seluruh `flutter test` lulus (46 uji).
- Repo aplikasi ini **tidak punya** golden test massal Tashil (yang ada di proyek
  Tashil terpisah), jadi tidak ada golden yang perlu diregenerasi di sini.

## Kalkulator Citizen
Aplikasi ini tidak punya halaman kalkulator Citizen / teks SHIFT+MODE, jadi
perbaikan "SETUP → CLR" tidak berlaku di repo ini.
