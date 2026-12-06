# Audit konsistensi kriteria imkan rukyat & tafawut (7 Des 2026)

Permintaan alfin: periksa semua bagian aplikasi agar konsisten, termasuk
keputusan MABIMS.

## Keputusan MABIMS 2021
Tinggi hilal **minimal 3°** dan elongasi **minimal 6,4°** (dipakai Kemenag
sejak 2022) → `>= 3` dan `>= 6,4`. Tinggi = mar'i, elongasi = hakiki
(geosentrik). Ditambah syarat ijtimak sebelum ghurub (usia hilal > 0), sama
dgn mesin Python (`umur > 0`).

## Temuan & perbaikan
1. **Satu sumber aturan.** Ambang sebelumnya ditulis di dua tempat
   (`HasilHisabDetail.memenuhiKriteria` dan `HijriService._hilalMemenuhiMabims`).
   Sekarang keduanya memanggil `cekKriteriaImkanRukyat()` di
   `lib/services/hisab_detail.dart`. Ambangnya memang sudah `>=` di kedua tempat.
2. **Syarat usia hilal > 0** belum ada di aplikasi (Python sudah). Ditambahkan
   untuk semua kriteria.
3. **Kalender/Home/widget metode Jean Meeus tidak sama dgn layar Hisab.**
   `HijriService` (dipakai Kalender, tanggal Hijriah Home, Detail, widget,
   kolom Meeus di Tabel Ijtimak) memakai tinggi bulan **geosentrik tanpa
   parallaks/refraksi**, sedangkan tab Jean Meeus di layar Hisab memakai
   tinggi **mar'i** dari `MeeusHisabService`. Di dekat ambang 3° keduanya bisa
   berbeda sehari. Sekarang `HijriService` memakai `MeeusHisabService` (mar'i +
   elongasinya). Fungsi posisi bulan lama yg tidak terpakai dihapus.
4. **Usia hilal Tashil di Tabel Ijtimak** dihitung sebagai jam ghurub − jam
   ijtimak pada hari yg sama, padahal hari hisab Tashil bisa beda hari.
   Diganti `TashilulAmtsilahAdapter.usiaHilalJam()` (lintas hari, sama dgn
   layar Hisab).

## Sudah konsisten (tidak diubah)
- Lima metode di layar Hisab, Tabel Ijtimak, Kalender (perbandingan metode),
  Detail, dan dropdown kriteria memakai aturan yg sama.
- Teks "Tinggi hilal ≥3°, elongasi ≥6.4°" di Detail sudah benar.
- Pembulatan tafawut `>= 30` (detik & menit) hanya dipakai di
  `HisabTashilulAmtsilahService._lookupTafawut`; tidak ada pembacaan tabel
  tafawut lain di aplikasi.

## Uji
- Baru: `test/kriteria_imkan_rukyat_test.dart` (tepat 3,000°/6,400° memenuhi;
  2,999°/6,399° tidak; usia ≤ 0 tidak).
- Seluruh `flutter test`: 51 uji lulus; `flutter analyze`: tanpa error.

## Dampak (diukur)
Perbandingan awal bulan metode Jean Meeus lama vs baru, 1440–1460 H, di
Kediri, Banda Aceh, Jayapura (756 bulan): **5 berbeda** (semua mundur sehari,
tinggi geosentrik lama ≥ 3° tetapi mar'i < 3°):

| Lokasi | Bulan | Baru (mar'i) | Lama (geosentrik) |
|---|---|---|---|
| Banda Aceh | Rajab 1447 | 22 Des 2025 (2,66°) | 21 Des 2025 (3,10°) |
| Banda Aceh | Rajab 1448 | 11 Des 2026 (2,65°) | 10 Des 2026 (3,08°) |
| Banda Aceh | Jumadil Akhir 1454 | 7 Sep 2032 (2,92°) | 6 Sep 2032 (3,37°) |
| Jayapura | Dzulhijjah 1449 | 27 Apr 2028 (2,61°) | 26 Apr 2028 (3,04°) |
| Jayapura | Jumadil Akhir 1454 | 7 Sep 2032 (2,85°) | 6 Sep 2032 (3,29°) |

Kediri: tidak ada yg berubah.
