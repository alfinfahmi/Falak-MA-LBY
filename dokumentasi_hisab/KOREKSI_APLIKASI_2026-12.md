# Koreksi Aplikasi — Desember 2026

Sumber: dokumen "Koreksi Aplikasi.docx" dari alfin (6 Des 2026), berisi
tangkapan layar aplikasi saat ini dan acuan dari aplikasi falak lain.
Versi aplikasi dinaikkan ke **1.0.18+19**.

## 1. Beranda: kartu jam & kalender berlatar hijau
Koreksi: "Background warna hijau, warna font menyesuaikan" (kartu WIB/Istiwa'
dan kalender di Home).

- `lib/widgets/waktu_clock_widget.dart`: latar `AppColors.emerald` (sama
  dengan kartu waktu shalat), jam WIB putih, Istiwa' emas muda, label putih
  transparan. Sama di mode terang & gelap.
- `lib/widgets/mini_calendar_widget.dart`: latar hijau; angka putih, Ahad
  merah muda (#FFB3B2), Jumat hijau muda (#8ED6AA), hari ini tetap kotak emas
  dengan teks gelap; tanggal Hijriah & pasaran putih transparan.

## 2. Kolom input Hisab tidak terlihat di mode terang
Penyebab: kolom Tahun H / Bulan / Kriteria Imkan Rukyat di header hijau
mewarisi `inputDecorationTheme` (isian abu sangat terang di mode terang),
sementara teksnya putih.
Perbaikan (`lib/screens/hisab_awal_bulan_screen.dart`): `filled: false` di
ketiga kolom + ikon panah dropdown putih.

## 3. Elongasi Hakiki / Mar'i
Koreksi: "Mungkin perlu ditambahkan, elongasi Hak/Mar."

- `HasilHisabDetail.elongasiMari` (`lib/services/hisab_detail.dart`): elongasi
  toposentrik (dari pengamat). Elongasi lama = **hakiki (geosentrik)** dan
  tetap dipakai kriteria MABIMS 2021 (kriteria resmi memakai elongasi
  geosentrik).
- Cara hitung: tinggi bulan toposentrik = hakiki − HP·cos(hakiki), HP =
  0,2666666/0,2725 (sama dengan rumus tinggi mar'i). Pengurangan akibat
  parallaks = E(horizon, tinggi hakiki) − E(horizon, tinggi toposentrik), dengan
  cos E = sin hS·sin hB + cos hS·cos hB·cos(AzB − AzS). Elongasi mar'i =
  elongasi hakiki metode − pengurangan itu. Dengan cara ini mar'i selalu sejalan
  dengan hakiki metode masing-masing (Meeus memakai konvensi azimut/tinggi
  matahari yang sedikit berbeda, selisih 0,2° bila dihitung langsung dari horizon).
- Kartu "Keadaan Hilal" kini 2 baris: Tinggi Hakiki / Tinggi Mar'i dan
  Elongasi Hakiki / Elongasi Mar'i.
- Contoh (Sya'ban 1448, Badas Kediri): Ephemeris hakiki 6,926° → mar'i
  5,954°; Meeus 6,943° → 5,971°; As-Syahru 7,028° → 6,056°.
- Uji: `test/elongasi_mari_test.dart`.
- **Belum divalidasi** terhadap angka elongasi toposentrik resmi (Kemenag/BMKG).

## 4. Kompas Kiblat
Acuan: kompas kiblat aplikasi lain (kotak info, piringan berskala, tombol
Kiblat/By Azimut, Rashdul Kiblat hari ini).

- `lib/widgets/qibla_compass.dart`: opsi `tampilanLengkap` — skala tiap 2°,
  angka derajat tiap 30°, penanda Ka'bah di tepi piringan, segitiga emas tetap
  di atas (arah hadap HP); callback `onHeadingChanged`. Kompas kecil di Detail
  tidak berubah.
- `lib/screens/compass_fullscreen_screen.dart` (ditulis ulang):
  - Kotak info: Posisi Device (live), Kiblat (derajat + mata angin), Jarak ke
    Ka'bah, petunjuk "Putar N° ke kanan/kiri" atau "Sudah lurus" (toleransi 3°,
    HP bergetar sekali saat lurus).
  - Tombol **Kiblat** / **By Azimut** (masukkan azimut bebas 0–360°).
  - **Rashdul Kiblat hari ini** (rumus Tashilul Amtsilah yang sama dengan
    Kalkulator).
  - Pemanggil (Home & Detail) kini mengirim `lokasi` untuk jarak & rashdul.

## 5. Widget layar HP
Acuan: pilihan widget aplikasi lain (jadwal shalat daftar, kalender bulanan).

- Dua widget baru: **Jadwal Shalat** (8 waktu hari ini, waktu berikutnya
  disorot) dan **Kalender Bulan Ini** (kisi Masehi + Hijriah).
- Semua widget berlatar hijau bersudut membulat; nama widget di daftar
  launcher kini jelas (Jam WIB & Istiwa', Waktu Shalat Berikutnya, Tanggal
  Hari Ini, Jadwal Shalat, Kalender Bulan Ini).
- Dart: `HomeWidgetSyncService._sinkronJadwal`, `_sinkronKalenderBulan`.
  Native: langkah workflow "Buat 5 Widget Android Home Screen".
- Generator diuji pada struktur folder tiruan (semua XML valid). **Kotlin belum
  dikompilasi / diuji di HP** — wajib dicek di build APK berikutnya.

## 6. Tampilan awal saat pertama dipasang
Acuan: alur sambutan aplikasi lain (sambutan → izin lokasi → izin notifikasi).

- `lib/screens/onboarding_screen.dart`: 3 halaman (web: 2, tanpa notifikasi).
  Izin lokasi via geolocator; izin notifikasi via
  `AdzanNotificationService.aktifkan()` (sekaligus menyalakan notifikasi adzan).
  Tombol Lewati / Nanti saja tersedia. Muncul sekali saja (Hive box
  `onboarding`, kunci `selesai_v1`), termasuk sekali untuk pengguna lama
  setelah update.
- Halaman sambutan memuat kotak keterangan (permintaan alfin): "Aplikasi ini
  masih dalam tahap uji coba", "Silakan kirim masukan bila menemukan kesalahan
  atau punya saran", "Belum boleh disebarluaskan". Halaman bisa digulir di
  layar pendek supaya tidak terpotong.
- `lib/screens/splash_screen.dart`: arahkan ke Onboarding bila belum pernah;
  teks splash lama "Koordinat Kec. Tashil" diganti "Falak MA-LBY".

## Belum dikerjakan (perlu keputusan)
- Tata letak Beranda gaya aplikasi acuan (baris tombol ikon + menu "Fitur
  Lain" berbentuk kisi) — di dokumen hanya berupa tangkapan layar tanpa
  keterangan, jadi belum diubah.

## Pengujian
- `flutter analyze`: tidak ada error (peringatan yang tersisa sudah ada sebelumnya).
- `flutter test`: semua lulus, termasuk uji baru elongasi mar'i dan layar kompas.
- Tampilan kartu Home, kompas, dan onboarding dicek lewat render uji (golden).

## Masih perlu diuji di HP
- Widget baru (kompilasi Kotlin, tampilan di launcher).
- Getaran & petunjuk "sudah lurus" di kompas dengan sensor sungguhan.
- Alur izin onboarding di Android 13+ (izin notifikasi).

## Pembaruan 7 Des 2026 (permintaan alfin)
- **Identitas sementara:** semua teks "LF Ma'had 'Aly Lirboyo -- MHM Kediri" /
  "Ma'had 'Aly Lirboyo" diganti "Lajnah Falakiyah" (footer, splash, layar
  sambutan, kompas, catatan kriteria di layar Hisab, PDF jadwal, deskripsi
  pubspec, judul/deskripsi web & catatan rilis di workflow, User-Agent geocoding).
  Tidak diubah: nama aplikasi "Falak MA-LBY", ID aplikasi `com.lflirboyo...`
  (wajib tetap agar update masuk), dan fitur "Jarak ke Lirboyo" di Detail.
- **Beranda kurang hijau:** hanya kartu waktu shalat yang berlatar hijau. Kartu
  jam dan kalender kembali netral (surface) dengan aksen hijau: garis tepi hijau
  tipis, label WIB/Istiwa' dan nama bulan hijau, Istiwa' emas, Ahad merah,
  Jumat hijau, hari ini kotak emas. Kartu Kompas Kiblat ikut bertepi hijau tipis.

## Pembaruan 7 Des 2026 (siang): Kamera Rukyat & kalender gaya cetak (v1.0.21+22)

Dari tangkapan layar uji alfin (Mojoroto, 10:15 WIB):

| Gejala | Penyebab | Perbaikan |
|---|---|---|
| Arah kamera "-130°" | flutter_compass di Android mengirim -180..180 | `KameraRukyatService.normalisasiArah` -> 0..360 |
| Kemiringan "-128°/-133°" | rumus lama `atan2(Z, Y)` terbalik tanda dan rusak saat HP lanskap (Y ≈ 0) | tinggi bidik = `atan2(-Z, √(X²+Y²))`: 0 = ufuk, +90 = zenit, sama di potret & lanskap; data accelerometer dihaluskan (low-pass) |
| "umur ~42,9 jam" pada 27 Jumadil Akhir | umur dihitung dari elongasi saja, padahal Bulan masih bulan tua (elongasi 21,8° SEBELUM ijtimak) | `waktuIjtimakTerdekat` (pilih ijtimak lewat selisih bujur, waktu dari Meeus bab 49 = mesin hisab) -> tampil "belum ijtimak (ijtimak ~X jam lagi)" |
| Panel menutupi layar di lanskap, koordinat menimpa nama lokasi, "Ganti" menimpa jam | panel setinggi isi tanpa batas; posisi tetap | lanskap: tombol jadi kolom kanan, panel kiri-bawah (lebar ≤ 380, tinggi dibatasi, bisa digulir); potret: panel maks 42% layar. Panel bisa diciutkan (default ringkas: Hilal + Matahari), "Detail & kalibrasi" untuk lokasi, ghurub, slider |
| Label "Matahari" & "Hilal" bertumpuk | label digambar tanpa cek tabrakan | label digeser kalau menimpa; panah dijaga di luar HUD & tombol; FOV ditukar sesuai orientasi (potret 45×60, lanskap 60×45); garis ufuk pakai proyeksi tan yang sama |

HUD atas kini menampilkan arah dan tinggi bidik. Tombol "Ganti" lokasi dibuat bergaris supaya terbaca.
Uji: `test/kamera_rukyat_service_test.dart` (6 uji). Belum diuji di HP: perlu dicoba lagi di potret & lanskap.

**Kalender (mode terang)** meniru kalender dinding cetak: baris = hari dengan label berwarna (Ahad merah, Jumat hijau, lainnya coklat tua) + nama hari Arab, kolom = pekan, angka Masehi besar, tanggal Hijriah (angka Arab) di pojok kanan atas, pasaran di bawah, kepala bulan bergaya cetak (nomor bulan, pil bulan Hijriah, nama bulan besar hijau). Mode gelap tetap grid lama.

### Revisi 7 Des 2026 (11.20 WIB)
- Nama hari dikembalikan ke ATAS (kolom = hari) di kedua kalender; gaya cetak dipertahankan: label hari berwarna (Ahad merah, Jumat hijau, lainnya coklat tua), angka Masehi besar, Hijriah di pojok kanan atas, pasaran di bawah, hari ini kotak emas. Komponen bersama: `lib/widgets/kalender_cetak.dart`.
- Kalender di Beranda (mode terang) kini memakai gaya yang sama.
- Detail hari di Kalender: kartu **Tashilul Amtsilah** ditambahkan ke perbandingan metode (4 kartu, lembar bisa digulir).
- Perbaikan `TashilulAmtsilahAdapter.cariIjtimakUtc`: tanggal ijtimak dulu ditaksir dari kalender tabular dan bisa meleset sehari (Rajab 1448 tampil 10/12, seharusnya 9/12). Sekarang dipilih tanggal yang membuat ijtimak Tashil paling dekat dengan ijtimak Meeus; JAM tetap murni dari tabel Tashil (selisih maksimal 36 menit vs Meeus pada 1445–1452 H). Kolom Tashil di Tabel Ijtimak ikut terkoreksi.

## Pembaruan 7 Des 2026 (12.00 WIB): arah Kamera Rukyat & widget (v1.0.22+23)

**Kamera Rukyat (laporan uji: arah 14° saat membidik Matahari di azimut 210°).**
- Penyebab: flutter_compass memberi arah SISI ATAS HP selama HP belum tegak (mode kamera baru aktif saat HP hampir vertikal). Saat membidik benda tinggi (Matahari 73°) HP hampir datar, sehingga arahnya terbalik ~180°.
- Perbaikan: `KameraRukyatService.azimutKamera` menghitung azimut arah bidik kamera (sumbu -Z) langsung dari accelerometer + magnetometer (Timur = M×G, Utara = G×Timur). Hasilnya tidak bergantung pada orientasi layar atau tinggi bidik. flutter_compass hanya jadi cadangan kalau magnetometer tidak ada. Saat kamera tegak lurus ke zenit, nilai terakhir dipakai.
- Preview kamera kini dikunci mengikuti orientasi tampilan (`lockCaptureOrientation`) supaya gambar tidak tampil miring 90° saat HP hampir datar.
- Uji: `test/kamera_rukyat_service_test.dart` (HP tegak ke utara → 0°, HP mendongak 73° ke azimut 210° potret & lanskap → 210°).
- Catatan: azimut mengacu utara MAGNETIK (deklinasi di Jawa ±1°, belum dikoreksi).

**Widget Android (5 widget) mengikuti gaya aplikasi.**
- Latar putih bersudut bulat dengan garis tepi hijau tipis; teks gelap, hijau hanya aksen; tulisan kecil "Lajnah Falakiyah".
- Isi menyesuaikan ukuran: baris memakai `layout_weight` (mengisi tinggi widget) dan teks `autoSize` (Android 8+).
- Kalender Bulan Ini: gaya cetak, yaitu label hari berwarna (Ahad merah, Jumat hijau, lainnya coklat), angka Masehi tebal, tanggal Hijriah (angka Arab) kecil di atas, pasaran di bawah, hari ini kotak emas.
- Tanggal Hari Ini: kotak hari berwarna dengan angka besar + bulan/tahun, tanggal Hijriah, pasaran.
- Jadwal Shalat: 8 baris mengisi tinggi widget, waktu berikutnya disorot hijau muda.
- Data baru dari aplikasi: `kal_hari`, `kal_angka`, `kal_bulan_tahun`, `kal_jenis`; sel `kalbln_sel` kini "masehi,hijriah(Arab),jenis,pasaran".
- Kode Kotlin/XML diperiksa (XML valid, skrip pembuat jalan), tapi belum dikompilasi; perlu dicek di build Actions & HP. Widget yang sudah terpasang mungkin perlu dihapus lalu ditambahkan ulang supaya tata letak baru terpakai.

## Pembaruan 7 Des 2026 (malam): mode gelap ikut gaya cetak (v1.0.23+24)
- Kalender Beranda & Kalender penuh kini memakai gaya cetak di mode gelap juga (permintaan alfin). Grid lama dihapus.
- Warna gelap di `KalenderCetak.warnaKolom/latarLabel(gelap: true)`: label hari Ahad merah tua, Jumat hijau tua, lainnya abu-coklat; angka Ahad merah muda, Jumat hijau muda, lainnya terang; hari ini tetap kotak emas; kartu memakai warna permukaan gelap.

## Pembaruan 7 Des 2026 (22.20 WIB): WIB & WIS sama jelas (v1.0.24+25)
- Kartu waktu shalat Beranda: nama waktu di atas, lalu jam WIB dan jam WIS (Istiwa') berdampingan dengan ukuran 26, tebal, putih, dipisah garis tipis (dulu WIS kecil & redup). Baris mengecil otomatis di layar sempit.

## Pembaruan 7 Des 2026 (22.30 WIB): widget Jam Istiwa' transparan (v1.0.25+26)
- Widget ke-6 "Jam Istiwa' (transparan)": tanpa latar, jam besar "HH:mm WIS" putih berbayang + baris "Senin Pon, 07/12/2026 M".
- Jam memakai TextClock dengan zona `istiwa_tz` = "GMT±hh:mm" (UTC + bujur×4 menit + equation of time, dibulatkan ke menit; dihitung aplikasi saat dibuka), jadi berjalan sendiri tanpa aplikasi aktif. Selisih maksimal ±30 detik akibat pembulatan menit; equation of time berubah < 30 detik/hari, diperbarui setiap aplikasi dibuka.
- Tanggal & pasaran dihitung di widget (pasaran = siklus 5 hari, 7 Des 2026 = Pon), diperbarui tiap refresh widget (≤ 30 menit).
- Widget "Jam WIB & Istiwa'": Istiwa' kini juga TextClock yang berjalan (dulu teks statis).
- Uji: `test/zona_istiwa_test.dart`. Kotlin belum dikompilasi lokal.

## Pembaruan 8 Des 2026: cek azimut Matahari & Bulan Tashil (v1.0.26+27)
Pembanding: Excel Tashil v4_41 dihitung ulang (LibreOffice) untuk Kras, Kab. Kediri (-7,9508°, 111,9616°, 89 m), Rajab 1448, tanggal hisab 28 (hari ijtimak Rabu Kliwon 9 Des 2026).

| Besaran | Excel v4_41 | Aplikasi (sekarang) |
|---|---|---|
| Azimut Matahari | -23°15'22.38" (B→S) | -23°15'22.35" |
| Azimut Bulan | -27°24'35.30" | -27°24'35.83" |
| Jarak Matahari–Bulan | 4°9'12.92" (selatan) | 4°9'13.48" |
| Tinggi hakiki | 3°44'27.86" | 3°44'22.66" |
| Tinggi mar'i | 2°29'52.18" | 2°29'46.98" |
| Elongasi | 6°23'28.29" | 6°23'24.71" |
| Lama hilal | 0j 12m 10d | 0j 12m 10d |
| Ghurub hilal | 17:54 | 17:54:57 |

- Azimut Matahari & Bulan cocok (selisih < 1"), konvensi sama: negatif = dari titik Barat ke Selatan.
- Diperbaiki: (1) konstanta paralaks tinggi mar'i 0.2752 → 0.272481 (sama Excel CD23); (2) lama hilal & ghurub hilal kini dari tinggi mar'i + refraksi + kerendahan ufuk (Excel CD25/CD35); dulu hanya mar'i/15 sehingga muksu ~2 menit terlalu pendek.
- Catatan: tinggi mar'i Tashil (= hakiki − paralaks − semidiameter, tanpa refraksi) memang ~1° lebih rendah dari mar'i As-Syahru/Meeus (hakiki − paralaks + semidiameter + refraksi + kerendahan ufuk). Itu perbedaan definisi, bukan salah hitung.
- Belum diubah (menunggu keputusan alfin): "Arah Rukyatul Hilal". Excel menampilkan jarak Matahari–Bulan ("4°9'12.92" dari titik Barat, Miring ke Selatan"), aplikasi menampilkan azimut Bulan dari titik Barat.

## Pembaruan 8 Des 2026: label azimut (v1.0.27+28)
- Layar Hisab Awal Bulan: label "Azimut" di kartu Data Matahari menjadi "Azimut Matahari", di kartu Data Bulan menjadi "Azimut Bulan".
- Nurul Hilal diberi satuan "cm" (mis. 0.927 cm).

## Pembaruan 7 Des 2026: ukuran jam WIB & Istiwa' (v1.0.28+29)
- Kartu jam Beranda: huruf jam WIB dan Istiwa' (WIS) kini SELALU sama besar, di format 24 jam maupun 12 jam. Ukurannya dihitung dari lebar kartu dan teks terpanjang (maks. 24), satu baris, tidak lagi berbeda antar-format (dulu 22 vs 17/18).
- Arah Rukyatul Hilal: diputuskan alfin tetap azimut hilal dari titik Barat (tidak diubah).
