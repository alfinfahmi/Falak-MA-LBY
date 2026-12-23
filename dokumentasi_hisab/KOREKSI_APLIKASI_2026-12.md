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

## Pembaruan 8 Des 2026: widget jam transparan gaya layar kunci + pilihan warna (v1.0.29+30)
Permintaan alfin: "Widget jam dibuat transparan. Dan apakah bisa diberi pengaturan warna", "buat indah seperti konsep iPhone terbaru".
- Widget "Jam WIB & Istiwa'": kini tanpa latar (transparan). Tanggal kecil di atas ("Selasa Pon, 8 Desember"), dua jam besar WIB dan WIS berdampingan (HH:mm, huruf sans-serif-medium, ukuran otomatis mengikuti besar widget), nama kecamatan kecil di bawah. Ukuran awal widget 250x110 dp.
- Widget "Jam Istiwa' (transparan)": ditata ulang serupa: tanggal di atas, jam besar di tengah, tulisan "WAKTU ISTIWA'" di bawah.
- Pengaturan warna: ikon palet di AppBar Beranda membuka "Warna Widget Jam" (Putih, Hijau, Oranye, Emas, Biru, Merah muda, Hitam) dengan pratinjau. Pilihan disimpan di kunci home_widget `widget_jam_warna` dan langsung diterapkan ke kedua widget jam (setTextColor di Kotlin, objek bersama `GayaJamKunci`).
- Detik tidak ditampilkan lagi di widget jam (gaya layar kunci). Jam di dalam aplikasi tetap berdetik.
- Belum dikompilasi lokal (Kotlin/XML widget dibuat oleh workflow); XML hasil skrip sudah dicek valid. Perlu build Actions dan uji di HP.

## Pembaruan 8 Des 2026: pratinjau & ukuran widget, arah rukyah (v1.0.30+31)
Laporan alfin: "preview widget gak tampak", "widget diperbesar ... item tetep kecil", "arah rukyah = 270 + azimut bulan, gak usah ada ket titik barat; ket cukup pada azimut (BS-BU)".
- Pratinjau widget: info widget kini memakai `previewLayout` (Android 12+), jadi daftar widget menampilkan tampilan widget yang sebenarnya. Dua widget jam transparan memakai salinan berlatar hijau gelap (`widget_jam_pratinjau`, `widget_istiwa_pratinjau`) agar teks putihnya terlihat. Ditambah `targetCellWidth/Height`. Android 11 ke bawah tetap menampilkan ikon aplikasi (batasan sistem).
- Ukuran isi widget: autoSize XML tidak lagi diandalkan (sering tidak diterapkan launcher pada widget). Sekarang `SkalaWidget` (Kotlin) menghitung skala = ukuran widget / ukuran dasar (min. lebar/tinggi, 0,7-4x) dan mengatur `setTextViewTextSize` semua teks di ke-6 widget. Setiap widget menangani `onAppWidgetOptionsChanged`, jadi teks ikut membesar/mengecil begitu widget diubah ukurannya.
- Hisab Awal Bulan, Data Bulan: "Arah Rukyatul Hilal" = 270 + Azimut Bulan (dari titik Utara searah jarum jam, 0-360), tanpa keterangan "dari titik Barat". Keterangan BU/BS cukup di baris Azimut Bulan.
- Kotlin/XML widget belum dikompilasi lokal; XML hasil skrip sudah dicek valid.

## Pembaruan 8 Des 2026: menu Hitungan Wafat (v1.0.31+32)
Usulan alfin: "menu perhitungan 7, 40, 100, pendak buat orang meninggal".
- Menu baru "Hitungan Wafat" di Beranda (kotak ke-8). Pilih tanggal wafat, lalu muncul tanggal: 3 hari (nelung), 7 hari (mitung), 40 hari (matang puluh), 100 hari (nyatus), pendak pisan, pendak pindo, nyewu, masing-masing dengan hari + pasaran, tanggal Masehi, tanggal Hijriah, malam peringatannya, dan "x hari lagi / lalu".
- Hari wafat = hari ke-1. Selisih: +2, +6, +39, +99, +353, +707, +999 hari, cocok dengan rumus lusarlu, tusaro, masarma, rosarma, patsarpat, jisarlu, nemsarma (diuji otomatis di test/hitungan_wafat_test.dart).
- Pilihan "Wafat setelah Maghrib": hitungan mulai hari berikutnya.
- Tanggal Hijriah memakai lokasi pengguna (cadangan Lirboyo, Kediri).
- Kode: lib/services/hitungan_wafat_service.dart, lib/screens/hitungan_wafat_screen.dart.

## Pembaruan 8 Des 2026: catatan wafat tersimpan + cadangan (v1.0.32+33)
Pertanyaan alfin: "Bagaimana agar catatan wafat, hari ke 3 7 40 dan 100 ini tidak hilang dari penginstall aplikasi".
- Hitungan Wafat kini punya kolom nama almarhum/almarhumah dan tombol "Simpan catatan". Catatan tersimpan tampil di daftar (dengan acara terdekat berikutnya); ketuk untuk membuka, ikon tong sampah untuk menghapus.
- Penyimpanan tiga lapis:
  1. Hive di HP (box `catatan_wafat`), tetap ada saat aplikasi di-update.
  2. Android Auto Backup (bawaan Android, tidak dimatikan di manifest): ikut dicadangkan ke akun Google dan dipulihkan otomatis saat instal ulang, bila Cadangan Google di HP aktif. Pemulihan otomatis hanya berlaku antar-APK dengan kunci tanda tangan yang sama.
  3. Menu "Cadangkan (kirim ke WA/Drive)": mengirim pesan teks berisi kode cadangan (penanda FALAK-MALBY-WAFAT-v1 + base64 JSON). Menu "Pulihkan dari cadangan": tempel pesan itu; bisa di HP lain.
- Kode: lib/services/catatan_wafat_service.dart; uji cadangan-pulihkan di test/hitungan_wafat_test.dart.

## Pembaruan 8 Des 2026: Catatan Kegiatan + alarm (v1.0.33+34)
Usulan alfin: "catatan kegiatan tiap tgl perharinya.. Kasih alarm".
- Kalender: ketuk tanggal -> bagian "Catatan kegiatan" (tambah/ubah/hapus). Tanggal yang punya kegiatan diberi titik hijau di Kalender penuh dan kalender Beranda.
- Ikon catatan di AppBar Kalender membuka "Catatan Kegiatan": daftar kegiatan akan datang & sudah lewat, tombol "+ Kegiatan", menu Cadangkan/Pulihkan.
- Setiap kegiatan: nama, catatan, tanggal, alarm pengingat (jam bisa dipilih, default 07:00). Alarm memakai notifikasi terjadwal berbunyi lewat jalur suara Alarm; tepat waktu bila izin "Alarm & pengingat" diberikan (Android 12+), selain itu mendekati waktu.
- Hitungan Wafat: tombol "Pasang alarm pengingat 3, 7, 40, 100 ... nyewu" untuk catatan yang tersimpan; membuat kegiatan + alarm jam 07:00 pada hari malam peringatan untuk setiap acara yang belum lewat. Menghapus catatan wafat ikut menghapus alarmnya.
- Cadangan teks kini memuat catatan wafat DAN kegiatan (cadangan lama tetap bisa dipulihkan). Setelah dipulihkan, alarm dijadwalkan ulang; alarm juga dijadwalkan ulang setiap aplikasi dibuka.
- PERBAIKAN PENTING: manifest Android sebelumnya tidak mendaftarkan receiver flutter_local_notifications & izin POST_NOTIFICATIONS/RECEIVE_BOOT_COMPLETED/SCHEDULE_EXACT_ALARM, sehingga notifikasi terjadwal (termasuk adzan) kemungkinan tidak pernah berbunyi. Kini ditambahkan oleh workflow (langkah "Tambahkan izin & receiver notifikasi terjadwal").
- Notifikasi adzan kini memakai id tetap (100-104) dan hanya membatalkan notifikasi adzan (dulu cancelAll() ikut menghapus alarm kegiatan).
- Kode: lib/services/kegiatan_service.dart, lib/widgets/kegiatan_widgets.dart, lib/widgets/cadangan_data.dart, lib/screens/kegiatan_screen.dart; uji test/kegiatan_test.dart.

## Pembaruan 8 Des 2026: lompatan tanggal + tema warna (v1.0.34+35)
Usulan alfin: "Penambahan tema.. Lompatan tgl".
- Lompatan tanggal (Kalender): ikon kaca pembesar di samping nama bulan (atau ketuk nama bulan) membuka "Lompat ke Tanggal": Hari ini; pilih tanggal Masehi; tanggal Hijriah (tgl, bulan, tahun H, dihitung dgn hisab aplikasi & lokasi; tanggal 30 di bulan 29 hari ditolak); maju/mundur N hari dari tanggal terakhir dibuka (mis. +40 hari). Kalender pindah ke bulan tujuan dan detail tanggalnya langsung terbuka. Uji: test/lompat_tanggal_test.dart (Hijriah<->Masehi bolak-balik sepanjang 2026).
- Tema warna: ikon palet di Beranda kini "Tema & warna widget". Pilihan: Hijau Zamrud (bawaan), Biru Samudra, Toska, Coklat Kayu, Merah Marun, Ungu Anggur, Abu Batu. Mengganti warna utama di mode terang & gelap; emas tetap aksen. Disimpan di Hive (box `tampilan`); aplikasi dibangun ulang dan kembali ke Beranda saat tema diganti.
- Teknis: AppColors.emerald/primaryLight/primaryDark/emeraldDark/emeraldLight kini getter dari `AppColors.tema` (13 pemakaian `const` disesuaikan). Warna Jumat di kalender tetap hijau di semua tema (tradisi kalender cetak).

## Pembaruan 8 Des 2026: widget jalan sendiri, pratinjau widget, kompas kiblat (v1.0.35+36)
Laporan alfin: "widget langsung tampak gambaran widget-nya ketika dipasang bisa?", "ketika aplikasi tidak dibuka widget tidak berjalan; sudah masuk Ashar widget tetap Dhuhur", "arah kiblat di awal berjalan, kemudian tidak berubah, malah ke arah berlawanan" (tablet/HP lipat).
- Widget berganti sendiri: aplikasi kini mengirim data 35 hari ke depan (`harian_data`: tanggal, Hijriah, 8 waktu shalat per hari) dan kalender bulan ini + bulan depan (`kalbln_yyyymm`). Di Kotlin, `DataHarian` memilih data hari ini, dan `PenjadwalWidget` memasang AlarmManager ke waktu shalat berikutnya / tengah malam; `WidgetTickReceiver` memperbarui ke-6 widget lalu menjadwalkan lagi. Juga berjalan setelah HP restart, aplikasi diperbarui, atau jam/zona/tanggal diubah. Widget Waktu Shalat menampilkan "(besok)" setelah Isya'. Cukup buka aplikasi sekali tiap ~1 bulan.
- Pratinjau widget: gambar PNG per widget (`android_widget_preview/`, dibuat oleh `tool_widget_preview/buat_pratinjau.py`) dipasang sebagai previewImage, untuk launcher/Android yang tidak memakai previewLayout. (Tangkapan layar alfin masih "Jam WIB & Istiwa' 3x1" = build lama sebelum v1.0.30.)
- Kode Kotlin widget + MainActivity kini dikompilasi uji di sandbox (kotlinc 2.0 + android-all API 34 + stub home_widget/Flutter): lulus tanpa error.
- Kompas Kiblat: arah tidak lagi dari flutter_compass, tetapi dihitung dari accelerometer + magnetometer (`KompasService`): HP mendatar = arah sisi atas layar dengan koreksi rotasi layar Activity (kanal `falak/tampilan` di MainActivity; benar di tablet/HP lipat), HP tegak = arah belakang HP (tidak melompat 180°), sensor diulang otomatis bila berhenti > 2,5 detik; flutter_compass hanya cadangan bila magnetometer tidak ada. Uji: test/kompas_service_test.dart.

## Pembaruan 8 Des 2026: Kiblat Arah Matahari (v1.0.36+37)
Masukan pengguna (lewat alfin, gambar contoh): "model diagram pakai sinar matahari, karena kompas HP sensornya beda-beda, arahnya bergerak".
- Layar Kompas Kiblat: tombol baru "Kiblat Arah Matahari (tanpa sensor kompas)" membuka diagram statis (lib/screens/kiblat_matahari_screen.dart).
- Isi: tanggal & jam berjalan (zona lokasi), Rashdul Kiblat I & II hari ini, kotak Azimut Kiblat / Azimut Matahari / Azimut Bayangan (= matahari + 180°), piringan azimut yang DIPUTAR sehingga matahari selalu di atas (garis oranye), bayangan di bawah (garis abu-abu), garis hijau + Ka'bah = kiblat; lintang/bujur (DMS & desimal), ketinggian, alamat. Tombol jeda membekukan waktu.
- Cara pakai: HP mendatar, garis oranye diarahkan ke matahari (atau garis abu-abu sejajar bayangan benda tegak) -> garis hijau menunjuk kiblat. Tidak memakai magnetometer. Bila matahari di bawah ufuk, ada peringatan.
- Azimut matahari: KameraRukyatService.posisiMatahariSaatIni (presisi rendah, cukup untuk arah). Uji render: Kras, 8 Des 2026 15:47 WIB -> azimut matahari 248,57°, sesuai contoh aplikasi lain (248,44° pada 15:35).

## Perbaikan workflow: build gagal "Unrecognized named-value: 'h'" (8 Des 2026)
- GitHub Actions membaca teks `${{ ... }}` di mana pun dalam workflow sebagai ekspresi, termasuk di dalam skrip Python yang menulis Kotlin. Dua template string Kotlin (`"${h.hariH} ..."` di DataHarian.hijriah dan `"${c.get(DAY_OF_MONTH)}"` di widget kalender) ditulis lewat f-string sebagai `${{...}}`, sehingga workflow ditolak.
- Diganti dengan penggabungan string biasa (`h.hariH + " " + ...` dan `.toString()`). Hasil Kotlin sama. Kode aplikasi tidak berubah (versi tetap 1.0.36+37).

## v1.0.37+38: tanggal Hijriyah di widget jam transparan (8 Des 2026)
- Permintaan alfin: widget transparan belum ada versi Hijriyah / Masehi + Hijriyah. Dibuat sebagai pilihan (bukan widget baru), berlaku untuk kedua widget jam transparan ("Jam WIB & Istiwa'" dan "Jam Istiwa'").
- Menu: ikon palet di Beranda, bagian "Tanggal di Widget Jam": Masehi / Hijriyah / Masehi + Hijriyah. Bawaan: Masehi + Hijriyah. Kunci widget `widget_jam_tanggal` (masehi | hijriah | keduanya).
- Tampilan:
  - Masehi: "Selasa Pon, 8 Desember".
  - Hijriyah: "Selasa Pon, 28 Jumadil Akhir 1448 H".
  - Masehi + Hijriyah: baris 1 "Selasa Pon, 8 Desember 2026", baris 2 (sedikit lebih kecil) "28 Jumadil Akhir 1448 H".
- Tanggal Hijriyah diambil dari data harian 35 hari (`harian_data`, sama dengan kalender aplikasi/kriteria mar'i), jadi tetap berganti sendiri tengah malam tanpa membuka aplikasi. Cadangan: `kal_tanggal_hijri`.
- Kotlin: `GayaJamKunci.barisTanggal` + `pasangTanggal`; layout menambah `jam_tanggal2` / `istiwa_tanggal2` (disembunyikan bila tidak dipakai) dan ikut diskalakan saat widget diperbesar. Kotlin hasil workflow lolos uji kompilasi (Android 14 + stub).

## v1.0.38+39: pengaturan & lokasi pengguna tersimpan (8 Des 2026)
Laporan alfin: format 12 jam kembali ke 24 jam setelah aplikasi ditutup; pengaturan lain dan koordinat lokasi yang ditambahkan juga harus tersimpan.

Yang dulu TIDAK tersimpan dan sekarang tersimpan (Hive):
- Format jam Beranda 12/24 jam (box `tampilan`, kunci `format_24_jam`).
- Mode terang/gelap (kunci `mode_tema`; dulu selalu kembali "ikut sistem").
- Kamera Rukyat: mode malam (merah) dan grayscale.
- Kompas Kiblat: azimut tujuan "By Azimut" terakhir.
- Lokasi yang dipilih di tiap menu (box `lokasi_pilihan`): Hisab Awal Bulan (markaz), Kalender, Tabel Ijtimak, Kamera Rukyat, Kalkulator (Rashdul & Konversi). Saat menu dibuka lagi, lokasi itu dipakai; memilih "Gunakan Lokasi GPS" kembali ke GPS.
- Lokasi Beranda dari koordinat manual / titik kustom (dulu hilang karena hanya id yang disimpan dan id itu tidak ada di data kecamatan).

Fitur baru di lembar Pilih Lokasi:
- Tombol "Masukkan Koordinat Manual": nama, lintang, bujur (desimal atau derajat-menit-detik, mis. "7 48 44 LS", "112 1 30 BT"), ketinggian, zona waktu. Langsung tersimpan.
- Daftar "Lokasi tersimpan" (koordinat manual + lokasi yang pernah dipilih, maks. 30), bisa dihapus satu per satu.
- Pencarian kini juga menemukan titik kustom (menu Tambah Titik) dan lokasi tersimpan.

Yang memang sudah tersimpan sebelumnya: tema warna, warna & tanggal widget jam, pengaturan waktu shalat, metode/kriteria hisab, adzan, titik kustom (Tambah Titik), catatan wafat, kegiatan, lokasi Beranda dari daftar kecamatan.
Tes baru: test/pengaturan_tersimpan_test.dart (75 tes lulus).

## v1.0.39+40: logo & nama baru AFLAK (8-9 Des 2026)
- Logo baru dari alfin: "AFLAK by Ma'had Aly Lirboyo". Pesan pembuat ikon: tulisan di bawah ikon hanya di layar pembuka; setelah terpasang, ikon tanpa tulisan.
- Nama aplikasi diganti menjadi **AFLAK** (keputusan alfin 9 Des 2026): label Android & iOS, judul aplikasi, judul Beranda, sambutan, judul web/manifest, rilis GitHub, album galeri Kamera Rukyat, teks cadangan. App ID tetap com.lflirboyo.pencari_kecamatan (pengguna lama cukup update). Penanda cadangan FALAK-MALBY-WAFAT-v1 tetap agar cadangan lama bisa dipulihkan.
- Ikon (assets/images): app_icon.png (kotak membulat, Android lama/iOS/web), app_icon_background.png (ikon penuh tanpa sudut untuk adaptive icon; lambang ~60% di tengah agar tidak terpotong masker lingkaran), app_icon_foreground.png transparan. Dibuat dari gambar kiriman (ikon ~400 px, diperbesar) -> sedikit lembut; ganti dengan file asli resolusi tinggi (PNG >= 1024 px / SVG) dari pembuat bila ada, lalu bangun ulang dengan skrip yang sama.
- Layar pembuka: native splash latar putih + logo lengkap (splash_logo.png); Android 12+ ikon di tengah + tulisan "AFLAK by Ma'had Aly Lirboyo" sebagai branding bawah (splash_android12.png, splash_branding.png). Layar muat Flutter (splash_screen.dart) & halaman sambutan memakai logo_aflak.png.
- Dicek lokal: flutter_launcher_icons & flutter_native_splash:create berhasil membuat mipmap/drawable (termasuk android12branding).
- Logo lama disimpan di luar repo (tidak dihapus dari riwayat git).

## v1.0.40+41: Jam Istiwa', perata waktu (E), dan GPS (10 Des 2026)
Masukan alfin (dengan tangkapan widget pengguna yang sudah di Prambon tetapi widget masih Karangrejo):
1. **Markaz berubah, jam istiwa' belum berubah.** Dulu jam Beranda memakai GPS sendiri, sedangkan kartu waktu shalat memakai markaz pilihan. Sekarang ada satu sumber, `LokasiCacheService.lokasiBeranda`: lokasi kartu waktu shalat Beranda (GPS terkini atau markaz pilihan). Jam WIB & Istiwa' Beranda serta SEMUA widget layar utama mengikuti lokasi itu, dan widget disinkronkan setiap kali lokasi Beranda dihitung ulang.
2. **Widget tertahan di lokasi lama.** Saat aplikasi dibuka lagi dari latar belakang (> 2 menit), kartu Beranda mengambil ulang GPS lalu memperbarui widget. Batasan: widget tidak bisa berpindah lokasi sendiri saat aplikasi sama sekali tidak dibuka (perlu izin lokasi latar belakang + hitung waktu shalat di Kotlin); cukup buka aplikasi sekali di tempat baru.
3. **Selisih ± terhadap WIB.** Kartu waktu shalat Beranda: baris "Istiwa' = WIB +0:35:01"; tabel Waktu Shalat (detail lokasi): di bawah judul kolom Istiwa'.
4. **E dari rumus sampai detik, pukul 05.00 GMT (WIB) / 04.00 GMT (WITA) / 03.00 GMT (WIT)** = pukul 12.00 waktu daerah. `HisabService.perataWaktuMenit` & `selisihIstiwaDetik`; dipakai waktu shalat (dulu data matahari diambil 12.00 GMT), jam Istiwa' Beranda (dulu E dihitung tiap detik dari jam HP), dan widget. Jam Istiwa' Beranda kini dihitung dari UTC + zona lokasi, tidak bergantung zona/jam HP. Catatan: jam widget (TextClock Android) hanya bisa digeser per menit, jadi di widget selisihnya dibulatkan ke menit; detik akurat ada di aplikasi.
5. **Pembaruan GPS sering gagal.** Dulu `getCurrentPosition()` tanpa batas waktu (akurasi "best") bisa menunggu tanpa akhir di dalam ruangan / HP tanpa layanan Google. Sekarang `ambilPosisiGps()` (lib/services/gps_helper.dart): akurasi tinggi maks. 15 detik -> akurasi sedang via LocationManager Android maks. 15 detik -> posisi terakhir yang diketahui HP. Dipakai di semua tempat pengambilan GPS.
Tes baru: test/perata_waktu_test.dart (77 tes lulus).

## v1.0.41+42: format 12 jam di widget + jam & lokasi acara (10 Des 2026)
- **Widget jam ikut format 12/24 jam aplikasi.** Dulu TextClock widget dikunci "HH:mm". Kini aplikasi mengirim `widget_format_24` ("1"/"0") saat format diganti di Beranda dan setiap sinkron; Kotlin `GayaJamKunci.pasangFormat` memasang "h:mm" (12 jam) atau "HH:mm" (24 jam) ke format12Hour & format24Hour, untuk jam WIB & Istiwa' (widget "Jam WIB & Istiwa'") dan widget "Jam Istiwa'". Kotlin lolos uji kompilasi.
- **Kegiatan: jam acara & lokasi acara.** Form Tambah/Ubah Kegiatan punya kolom "Lokasi acara (opsional)" dan "Jam acara (opsional)", terpisah dari jam alarm pengingat. Tampil di kartu kegiatan ("Acara jam 19:30 • Masjid ...") dan di isi notifikasi alarm ("Jam 19:30 • lokasi • catatan"). Disimpan di JSON (`menit_acara`, `lokasi`), ikut cadangan; data lama tetap terbaca.
Tes: 78 lulus.

## v1.0.42+43: foto lampiran di pengingat kegiatan (10 Des 2026)
- Permintaan alfin: pengingat bisa menyimpan foto undangan dll. Form Kegiatan punya baris "Foto (undangan, dll.)" dengan tombol kamera dan galeri; bisa beberapa foto, tiap foto bisa dihapus (X). Foto tampil sebagai gambar kecil di kartu kegiatan; diketuk -> layar penuh (geser antar-foto, cubit untuk memperbesar).
- Paket baru: image_picker ^1.2.4 (image_picker_android 0.8.13 memakai build.gradle.kts + Kotlin bawaan AGP, tidak bermasalah seperti file_picker).
- Foto disalin ke folder aplikasi `kegiatan_foto/` (diperkecil maks. 1600 px, kualitas 85), jadi tidak hilang walau foto asli di galeri dihapus. Dihapus otomatis saat kegiatan dihapus, saat foto dibuang dari form, atau saat form ditutup tanpa simpan. Disimpan di JSON kegiatan (`foto`: daftar path).
- Batasan: cadangan teks (bagikan/pulihkan tempel) hanya memuat data kegiatan, BUKAN file fotonya; di HP baru fotonya tampil sebagai ikon rusak. Android Auto Backup ikut membawa folder aplikasi (batas 25 MB).

## v1.0.43+44: notifikasi adzan, format 12 jam, elongasi mar'i, ghurub sampai detik (13 Des 2026)
1. **Notifikasi adzan tidak berbunyi** -- penyebab yang ditemukan:
   - selalu dijadwalkan mode "exact"; di Android 14 izin SCHEDULE_EXACT_ALARM default DITOLAK untuk instalasi baru, sehingga `zonedSchedule` gagal (exception) dan TIDAK ADA notifikasi yang terjadwal;
   - hanya hari ini yang dijadwalkan; besoknya kosong bila aplikasi tidak dibuka;
   - mengaktifkan notifikasi di pengaturan tidak langsung menjadwalkan apa pun.
   Perbaikan: `jadwalkanBeberapaHari` (7 hari x 5 waktu, id 100-169) dipanggil setiap Beranda menghitung lokasi, saat notifikasi diaktifkan, dan saat volume diubah; mode exact hanya bila diizinkan, selain itu inexact (tetap muncul); manifest menambah USE_EXACT_ALARM (otomatis diizinkan Android 13+); `aktifkan()` juga meminta izin "Alarm & pengingat"; layar Notifikasi Adzan punya tombol **Uji notifikasi** (langsung + terjadwal 1 menit) dan peringatan bila izin alarm tepat belum aktif. Isi notifikasi menyebut jam & lokasi.
2. **Format 12 jam**: jam WIB 12 jam kini memakai label yang sama dengan Istiwa' (Pagi/Siang/Sore/Malam, bukan AM/PM); jam di kartu waktu shalat Beranda juga ikut format 12/24 jam.
3. **Elongasi kartu atas Hisab Awal Bulan** kini Elongasi Mar'i (sama dengan kartu Keadaan Hilal), dengan keterangan kecil nilai hakiki. Kriteria MABIMS masih memakai elongasi hakiki (geosentrik) -- menunggu keputusan alfin.
4. **Ghurub sampai detik**: Meeus, Meeus presisi tinggi, dan HijriService dulu membulatkan pencarian ghurub ke menit (tinggi hilal bisa meleset ~0,1 derajat). Kini sampai milidetik.
   Perbandingan Thulus Syamsi Rajab 1448 (ijtimak 3:16:58 WIB, ghurub 17:56:15, hakiki 05°54'00", mar'i 05°05'24", elongasi 07°00'28"), Lirboyo: As-Syahru ghurub 17:56:08, hakiki 05°57'23", elongasi 07°01'59"; Ephemeris 17:56:10, 05°50'53", 06°55'51". Ijtimak aplikasi 03:24:23 WIB (Meeus/ELP, cocok data astronomi), Thulus 7 menit lebih awal. Selisih terbesar ada di tinggi MAR'I karena definisi koreksinya berbeda (As-Syahru: hakiki - paralaks + semidiameter + refraksi + kerendahan ufuk = ~05°38'; Tashil: hakiki - paralaks - semidiameter = ~04°41'; Thulus 05°05'). Menunggu rumus mar'i Thulus Syamsi dari alfin.

## v1.0.44+45: tinggi mar'i Tashil sesuai kitab hlm. 90 (13 Des 2026)
- Rujukan: foto Tashilul Amtsilah hlm. 90 (kiriman alfin). i = H - (0°16' : 0.2752) cos H - 0°16'; **Hm (irtifa' al-hilal al-mar'i) = i + 0.0167 : tan(i + 7.31 : (i + 4.4)) + 0.0293 x akar(tinggi tempat)**; muksu O = Hm : 15; elongasi = cos^-1(sin D sin S + cos D cos S cos(R - T)) (hakiki).
- Dulu yang ditampilkan sebagai "Tinggi Mar'i" Tashil baru nilai i (tanpa refraksi & kerendahan ufuk), ~0,4° terlalu rendah. Sekarang Tinggi Mar'i = Hm (muksu tetap Hm : 15 seperti sebelumnya). Konstanta paralaks tetap 0.272481 (Excel v4_41; kitab 0.2752, beda < 1').
- Hasil Lirboyo (-7.8166, 111.9936, 70 m), akhir Rajab 1448: hakiki 5°55'27" / mar'i 5°06'11" / elongasi 7°01'18"; Thulus Syamsi: 5°54'00" / 5°05'24" / 7°00'28" (selisih < 1,5').
- Dampak: tinggi mar'i Tashil naik ~0,4° di semua tempat (Hisab Awal Bulan, Tabel Ijtimak, kartu Tashil di Kalender), sehingga kasus perbatasan kriteria Tashil bisa berubah.

## v1.0.45+46: kriteria MABIMS & tulisan Beta (13 Des 2026)
- Keputusan alfin: kriteria mengikuti praktik Kemenag RI & BRIN -> MABIMS 2021 dicek dengan tinggi hilal mar'i >= 3° dan elongasi HAKIKI (geosentrik) >= 6,4° (tidak berubah). Kartu atas Hisab menampilkan elongasi mar'i dengan keterangan nilai hakiki.
- Tulisan "Beta • Aplikasi masih tahap uji coba" di bawah "Lajnah Falakiyah" pada footer semua layar (WatermarkFooter) dan layar Kompas Kiblat.

## v1.0.46+47: perbandingan layar Tashil (Mojoroto) dgn Thulus Syamsi (13 Des 2026)
- Layar yang dikirim alfin adalah tab **Tashilul Amtsilah** (azimut matahari 22°35'58,75" sama persis), lokasi GPS bernama "Mojoroto" dengan **ketinggian 0 m**. Hampir semua selisih (ghurub 1 menit lebih awal, hakiki 6,17°, azimut, kedudukan) karena ketinggian 0 m. Dengan 70 m hasil Tashil: ghurub 17:56:13 (Thulus 17:56:15), hakiki 5°55'27" (5°54'00"), mar'i 5°06'11" (5°05'24"), azimut matahari 22°38'16" (22°38'22"), azimut hilal 23°01'15" (23°01'38"), kedudukan 0°22'59" (0°23'16"), lama hilal 0j20m25d (0j20m22d).
- **Ketinggian GPS**: HP sering memberi altitude 0; kini bila GPS tidak memberi ketinggian, dipakai ketinggian kecamatan terdekat dari data aplikasi (Mojoroto 75 m). Juga untuk titik GPS terakhir (offline).
- **Jam "03:23:60"**: jam/derajat kini dibulatkan ke detik dulu lalu dipecah (sisa dibawa ke menit) -> 03:24:00. Jam ijtimak juga memakai milidetik.
- **Jam Ijtimak (rumus kitab)**: tab Tashil menampilkan baris tambahan jam ijtimak menurut rumus kitab (C + (Z - A) : (F - W)) = 03:15:24 WIB untuk Rajab 1448 (Thulus 3:16:58). Baris "Tanggal & Jam" tetap ijtimak astronomis (Meeus, 03:24 WIB) yang dipakai untuk usia hilal & penentuan bulan.
- **Nurul hilal Tashil** = akar((N - Y)² + Hm²) : 15 x 2,5 cm sesuai kitab hlm. 90 (dulu memakai tinggi hakiki): 1,03 -> 0,85 cm (Thulus 0,9).
- **Keadaan hilal**: dulu hanya dari tanda kedudukan ("Miring ke Selatan" walau selisih 0°23'). Kini dihitung kemiringan = atan(|kedudukan| : tinggi mar'i); di bawah 15° = **Terlentang**, selebihnya Miring ke Utara/Selatan. Batas 15° adalah taksiran (kitab Thulus: kemiringan ~4° = Terlentang); menunggu kaidah kitab dari alfin. Berlaku untuk semua metode.

## v1.0.47+48: kaidah keadaan hilal (13 Des 2026)
- Batas taksiran 15° diganti kaidah umum metode Ephemeris (NU Online, "Mengenal Data Ephemeris", https://www.nu.or.id/opini/mengenal-data-ephemeris-KIIHx): **tan KH = letak hilal dari matahari : tinggi hilal mar'i**. KH < 5° = Terlentang, KH > 85° = Tegak lurus, selain itu Miring mengikuti arah kedudukan hilal (utara/selatan matahari).
- Thulus Syamsi Rajab 1448: 0°23'16" : 5°05'24" -> KH ≈ 4,4° -> Terlentang (cocok dengan kitab).
- Baris baru "Kemiringan Hilal" (KH) di kartu Data Bulan.
- Rujukan lain yang ditemukan (berbeda kaidah): skripsi Walisongo (K. Daenuzi Zuhdi) memakai selisih azimut < 1° = terlentang; sistem Nurul Anwar memakai perbandingan MBT.

## v1.0.48+49: tab Tashil memakai ijtimak kitab saja (13 Des 2026)
- Keputusan alfin: "di tab Tashil ijtimak kitab saja, karena ini memang rumus Tashil; algoritma modern tampilkan di tempat yang sesuai".
- Tab Tashilul Amtsilah (Hisab Awal Bulan): "Tanggal & Jam" ijtimak kini dari rumus kitab C + (Z - A) : (F - W), ikut tanggal hisab yang dipilih (otomatis/manual), sampai detik. Rajab 1448: 8 Jan 2027 03:15:24 WIB (Thulus 3:16:58). Usia hilal & cek "ghurub sebelum ijtimak" tab ini juga dari ijtimak kitab. Baris "Jam Ijtimak (rumus kitab)" diganti keterangan "Sumber ijtimak: Rumus kitab Tashil".
- Ijtimak modern (Meeus/ELP, 03:24 WIB) tetap tampil di tab Jean Meeus, Meeus Presisi Tinggi, As-Syahru dan Ephemeris, serta di Tabel Ijtimak.
- TashilulAmtsilahAdapter.cariIjtimakUtc kini sampai detik (dulu dibulatkan ke menit) dan menerima tanggal hisab manual; ikut terpakai di kartu Tashil Kalender & kolom Tashil Tabel Ijtimak.

## v1.0.49+50 (13 Des 2026)
- Permintaan alfin: keterangan "Sumber ijtimak: Rumus kitab Tashil" di tab Tashil dihapus; cukup "Ijtimak akhir ..." dan "Tanggal & Jam" seperti biasa (nilainya tetap ijtimak kitab).

## v1.0.50+51: ikon tidak terpotong & suara adzan (14 Des 2026)
- **Ikon launcher terpotong** (laporan alfin, foto layar HP): dulu logo ikut "dipanggang" di lapisan latar adaptive icon dengan ukuran ~75%, padahal Android hanya menampilkan 2/3 bagian tengah (masker lingkaran/squircle), sehingga lengkung bulan & busur kanan terpotong. Sekarang: latar = pola biru 4 kotak (digambar ulang bersih: #10284A, #204A72/#28639B dipisah diagonal, #317BBC), latar depan = logo saja (dipisah dari gambar lama, transparan) selebar 34% kanvas, aman di semua bentuk masker. app_icon.png (iOS/web) logo 50% ubin; splash Android 12 ubin dikecilkan agar sudutnya tidak terpotong lingkaran. Warna web manifest jadi #10284A. Pratinjau: koreksi-2026-12/pratinjau_ikon_aflak.png.
- **Suara adzan** (Adzan.zip kiriman alfin, 6 rekaman): dikonversi mono 64 kbps, diam di awal/akhir dipotong, volume diseragamkan -> android_adzan/adzan_1..6.mp3 (total 7,8 MB). Workflow menyalin ke res/raw + keep.xml (agar tidak dibuang resource shrinker). Urutan: 1 = Audio 12-12 11.07.21 (3:16), 2 = 04.11.50 (2:37), 3 = 04.11.50 (1) (2:17), 4 = 04.11.51 (3:57), 5 = 04.11.51 (1) (0:25), 6 = 04.11.52 (4:16).
- Layar Notifikasi Adzan: pilihan "Suara Adzan" untuk Dzuhur/Ashar/Maghrib/Isya dan terpisah untuk Subuh (bawaan Adzan 1; ada juga "Nada bawaan HP"), tombol ▶ memutar contoh lewat notifikasi. Channel Android per suara+volume (adzan_sN_normal/keras); channel lama dihapus. Adzan diputar penuh sampai notifikasi digeser/diketuk. iPhone tetap nada standar (iOS membatasi suara notifikasi < 30 detik).

## v1.0.51+52: iqomah dipisah dari adzan (14 Des 2026)
- alfin: rekaman 04.11.51 (1) (0:25) adalah IQOMAH. File jadi android_adzan/iqomah.mp3; adzan sekarang 5 pilihan (Adzan 5 = 04.11.52, 4:16). keep.xml memuat @raw/iqomah.
- Pengingat Iqomah (bawaan mati): sakelar + jeda 1-30 menit setelah adzan (bawaan 10), tombol ▶ contoh. Notifikasi id 200-269, channel iqomah_normal/keras, ikut volume Normal/Keras.

## v1.0.52+53 (14 Des 2026)
- alfin: rekaman 04.11.52 (4:16) = adzan SUBUH. Pilihan ke-5 diberi nama "Adzan Subuh (4:16)" dan menjadi bawaan untuk notifikasi Subuh; Dzuhur-Isya bawaannya tetap Adzan 1.

## v1.0.53+54: penjadwalan notifikasi gagal di APK rilis + versi aplikasi (14 Des 2026)
- Uji alfin di HP: tombol "Uji notifikasi" -> notifikasi langsung muncul, tetapi penjadwalan gagal: PlatformException "Missing type parameter" di FlutterLocalNotificationsPlugin.loadScheduledNotifications. Penyebab: R8 (minify build rilis) membuang generic signature yang dibutuhkan Gson TypeToken milik flutter_local_notifications. Akibatnya SEMUA notifikasi terjadwal (adzan, iqomah, pengingat kegiatan) gagal -- inilah akar "notifikasi adzan tidak bunyi".
- Perbaikan: workflow menulis android/app/proguard-rules.pro (keepattributes Signature/*Annotation*/InnerClasses, keep com.dexterous.**, Gson TypeToken & turunannya, com.google.gson.**). Flutter Gradle plugin otomatis memakainya untuk build rilis.
- Versi aplikasi tampil di footer semua layar dan layar Kompas: "Beta v1.0.53 (54) • Aplikasi masih tahap uji coba" (package_info_plus, VersiAplikasi).

## v1.0.54+55: widget ke-7 "Kalender & Hitung Mundur Shalat" (14 Des 2026)
- Permintaan alfin: tanggal di widget kurang besar + hitung mundur masuk/habis waktu shalat, dibuat dalam SATU widget baru (widget lama tidak diubah).
- Tampilan (transparan, warna teks ikut pilihan palet Beranda): angka tanggal besar, di sampingnya hari + pasaran, bulan & tahun Masehi, tanggal Hijriyah; di bawahnya judul hitung mundur, angka hitung mundur besar (Chronometer, berjalan sendiri tiap detik), dan "Ashar 15:02 WIB • lokasi". Ukuran awal 4x3 sel, bisa diubah; teks ikut ukuran.
- Aturan judul: sedang di dalam waktu shalat -> "Waktu Dzuhur habis dalam" (Subuh habis saat Terbit; Isya' habis saat Subuh); di antara Terbit dan Dzuhur -> "Dzuhur masuk dalam". Data dari harian_data (35 hari); widget dibangunkan ulang tepat di setiap pergantian waktu (AlarmManager yang sudah ada).
- Kotlin lolos uji kompilasi; belum diuji di HP. Pratinjau: koreksi-2026-12/pratinjau_widget_kalender_hitung.png.

## v1.0.55+56: pengaturan latar transparan & warna untuk semua widget (15 Des 2026)
- Permintaan alfin: semua widget diberi pengaturan transparan dan warna.
- Menu palet Beranda: bagian baru "Latar Widget" (Terang / Gelap + Transparansi 0-25-50-75-100%) untuk widget Waktu Shalat, Tanggal, Jadwal Shalat, Kalender Bulan. "Warna Widget Jam" jadi "Warna Teks Widget": berlaku untuk 3 widget transparan dan untuk widget berlatar bila latarnya Gelap atau tembus >= 50%. Pratinjau langsung di lembar pengaturan.
- Android: drawable widget_bg_t25..t100 / g25..g100 / widget_bg_0; varian layout *_bayang (teks berbayang agar terbaca di wallpaper); Kotlin GayaLatar (pilih latar, layout, warna teks; aksen merah/hijau/emas versi terang di latar gelap; baris "berikutnya" di Jadwal jadi emas). Kunci: widget_latar, widget_latar_opak. Bawaan: Terang 0% (tampilan lama).
- 3 widget jam/hitung mundur tetap transparan dengan warna palet. Kotlin lolos uji kompilasi; belum diuji di HP.

## v1.0.56+57: widget dirapikan jadi 4 + pengaturan per widget (15 Des 2026)
- alfin menyetujui semua saran perapian widget.
- 7 widget digabung jadi 4:
  1. **Waktu Shalat** (WidgetJadwalProvider; gabungan Waktu Shalat Berikutnya + Jadwal Shalat): shalat fardhu berikutnya + jam, hitung mundur masuk/habis waktu, tanggal Masehi/Hijriyah, dan jadwal 8 waktu dua kolom. Kalau widget dikecilkan (tinggi < 150 dp) jadwal & footer disembunyikan. Bawaan 4x3.
  2. **Kalender & Hitung Mundur** (WidgetHitungProvider; menggantikan Tanggal Hari Ini): kalau pendek (< 140 dp) tampil tanggal saja. Bawaan transparan.
  3. **Jam** (WidgetJamProvider; gabungan Jam WIB & Istiwa' + Jam Istiwa'): pilihan per widget WIB + Istiwa' / Istiwa' saja / WIB saja. Bawaan transparan.
  4. **Kalender Bulan** (tetap).
- Widget Waktu Shalat Berikutnya, Tanggal Hari Ini dan Jam Istiwa' (provider Shalat, Kalender, Istiwa) dihapus: kalau sudah terpasang di layar HP, widget itu akan hilang/rusak setelah update dan perlu dipasang ulang dari pilihan baru.
- Pengaturan per widget (WidgetAturActivity): muncul saat widget dipasang; Android 12+ juga lewat tekan lama widget -> Atur/Edit. Isi: latar Terang/Gelap, transparansi 0-100% (langkah 25), warna teks (Bawaan/Putih/Hijau/Oranye/Emas/Biru/Merah muda/Hijau tua/Hitam), tampilan jam (Jam), tanggal Masehi/Hijriyah/keduanya (Jam, Kalender & Hitung Mundur). Kunci w<id>_latar/_opak/_warna/_jam/_tanggal. Bila belum diatur: bawaan dari menu palet Beranda (kini dijelaskan sebagai "Bawaan Widget"). Tombol kembali tetap memasang widget dengan bawaan.
- Gaya seragam: sudut 18 dp, jarak tepi 12 dp, huruf sans-serif-medium, footer "Lajnah Falakiyah" pada widget berlatar, varian *_bayang untuk teks di atas wallpaper.
- Pratinjau daftar widget: previewLayout dibuang, dipakai gambar PNG yang menyerupai tampilan asli (android_widget_preview/, tool_widget_preview/buat_pratinjau.py). Gabungan: koreksi-2026-12/pratinjau_4_widget.png.
- Kode widget Android dipindah dari skrip inline workflow ke tool_android/widget_android.py (Kotlin ditulis biasa, tanpa kurung ganda). Kotlin lolos uji kompilasi; 78 test lolos; belum diuji di HP.

## v1.0.57+58: perbaikan adzan, edit widget, format jam WIS/WIB (15 Des 2026)
1. **Adzan hanya bunyi sekali + kresek di awal.**
   - Akar: suara adzan dulu = suara NOTIFIKASI (channel flutter_local_notifications). Suara notifikasi diputar sistem dengan banyak batasan (dibisukan/dipotong saat notifikasi lama masih ada atau disentuh, dibatasi hemat baterai & "notification cooldown" pabrikan, alarm tidak-tepat bisa tertunda), sehingga rekaman 2-4 menit tidak andal. File adzan_1 juga mulai langsung di volume penuh (bekas pemotongan hening) -> letupan/kresek saat perangkat audio baru menyala.
   - Perbaikan: Android kini memakai pemutar native (tool_android/adzan_android.py -> Adzan.kt): AlarmManager tepat per jadwal (requestCode PendingIntent = id unik 100+hari*10+waktu, iqomah 200+...), AdzanReceiver -> AdzanService (foreground service mediaPlayback) dengan MediaPlayer baru tiap adzan, AudioAttributes USAGE_ALARM (Keras) / USAGE_NOTIFICATION (Normal), audio focus, wake lock, volume naik perlahan 1,2 detik, release()+reset() saat selesai/dihentikan/error. Notifikasi pemutar diam dengan tombol "Hentikan". Jadwal disimpan dan dipasang ulang setelah HP restart/jam diubah/aplikasi diperbarui. Bila sistem menolak layanan, cadangan = notifikasi bersuara.
   - Semua file suara diberi jeda hening 0,3 detik + fade-in 0,4 detik + fade-out 1 detik.
   - iOS tetap lewat notifikasi. Kode mati jadwalkanUntukHariIni dihapus.
2. **Widget tidak bisa diedit (tekan lama hanya Hapus).** Akar: sampai v1.0.55 widget belum punya Activity pengaturan. Sejak v1.0.56 info XML berisi android:configure=WidgetAturActivity + android:widgetFeatures="reconfigurable", dan Activity terdaftar di manifest (exported=true, intent-filter APPWIDGET_CONFIGURE). Tombol edit saat tekan lama hanya ada di Android 12+ dan launcher yang mendukungnya.
3. **Format 12/24 jam WIS ikut mengubah WIB.** Akar: satu kunci format_24_jam dipakai untuk WIB dan Istiwa'. Kini terpisah: format_24_jam (WIB + jam waktu shalat) dan format_24_jam_istiwa (bawaan = nilai WIB lama); kartu jam Beranda punya dua tombol ("WIB 24 jam • ganti", "Istiwa' 12 jam • ganti"); widget Jam memakai widget_format_24 dan widget_format_24_istiwa.
- Kotlin lolos uji kompilasi, 78 test lolos; belum diuji di HP.

## v1.0.58+59: menu Pasang Widget + Android lama (16 Des 2026)
- Permintaan alfin: menu di dalam aplikasi untuk memasang widget; widget bisa diatur di Android lama; widget disamakan dengan bawaan aplikasi Digital Falak (yang terakhir menunggu tangkapan layar widget Digital Falak dari alfin, karena tampilannya tidak tersedia di Play Store/web).
- Menu baru "Pasang Widget" (deretan menu Beranda, lib/screens/pasang_widget_screen.dart): 4 kartu widget dengan gambar pratinjau (assets/images/widget_preview_*.png, disalin otomatis oleh tool_widget_preview/buat_pratinjau.py), tombol "Pasang" (requestPinAppWidget lewat home_widget; Android 8+ dengan launcher yang mendukung) atau panduan pasang manual bila tidak didukung; daftar "Widget terpasang" dengan tombol "Atur" yang membuka WidgetAturActivity untuk widget itu (kanal falak/widget di MainActivity). Ini cara mengatur ulang widget di Android 11 ke bawah, yang tidak punya menu edit saat widget ditekan lama.
- Android lama: aplikasi minimal Android 7.0 (minSdk 24, batas Flutter 3.50; Android 6 ke bawah tidak bisa memasang aplikasi). Kode widget & pemutar adzan sudah dicek memakai API yang tersedia sejak Android 7 atau dijaga pemeriksaan versi (hitung mundur Chronometer API 24, layanan latar depan & channel API 26, jenis layanan API 29, reconfigurable API 31).
- Kotlin (termasuk MainActivity) lolos uji kompilasi; 78 test lolos; belum diuji di HP.

## v1.0.59+60: semua widget bawaan transparan (16 Des 2026)
- Permintaan alfin: "untuk warna default transparan". Semua 4 widget kini bawaannya transparan (opak 0) dengan teks putih berbayang; sebelumnya Waktu Shalat & Kalender Bulan berlatar putih. Pengaturan "Latar Widget" di menu palet Beranda kini menjadi bawaan untuk SEMUA widget (awal transparan); tiap widget tetap bisa diatur sendiri. Layout awal (sebelum digambar) juga transparan. Gambar pratinjau Waktu Shalat & Kalender Bulan diganti versi transparan.
- APK yang dikirim alfin ("uptodown-com.digital.falak.apk") ternyata aplikasi toko Uptodown (com.uptodown 7.48), bukan Digital Falak, jadi tidak berisi widget Digital Falak. Penyamaan dengan widget Digital Falak menunggu tangkapan layar.

## v1.0.60+61: widget disusun seperti widget Digital Falak (16 Des 2026)
- alfin mengirim APK Digital Falak 2.4.7 sebagai acuan. Dari APK hanya DILIHAT daftar widgetnya (Jam, Jadwal Sholat, Tanggal) dan gambar pratinjaunya untuk memahami susunan & isinya. Tidak ada kode, XML, gambar, font, atau resource yang disalin; semua layout & gambar AFLAK ditulis/digambar ulang sendiri, dengan logo AFLAK, latar bawaan transparan, aksen kuning-emas.
- **Jadwal Shalat** (dulu "Waktu Shalat", WidgetJadwalProvider), bawaan 4x4: jam besar + label zona di atas; baris judul (logo AFLAK, "Jadwal Shalat", chip hitung mundur ke waktu berikutnya mis. "Ashar -00:31", ikon roda gigi yang membuka pengaturan widget ini, berfungsi di semua versi Android); lokasi; garis; daftar 8 waktu satu kolom dengan zona ("14:52 WIB"), waktu berikutnya disorot. Pengaturan baru per widget: jam & jadwal dalam waktu daerah (WIB/WITA/WIT) atau Istiwa' (WIS; jadwal digeser dengan selisih Istiwa' dari aplikasi). Bila widget pendek, daftar disembunyikan.
- **Jam**: jam besar dengan zona di sebelah kanan ("07:12 WIB"), tanggal format angka di bawah: "Selasa Pon, 08/12/2026 M." dan "Selasa Pon, 17/06/1448 H." (Hijriyah berganti saat Maghrib). Pilihan WIB+Istiwa' / Istiwa' / WIB dan Masehi/Hijriyah/keduanya tetap ada.
- **Tanggal** (widget baru ke-5, WidgetTanggalProvider, 4x2): label "Tanggal", baris Masehi "Hari Pasaran, dd/mm/yyyy M.", garis, baris Hijriyah "Hari Pasaran, dd/mm/yyyy H." (berganti saat Maghrib).
- Kalender & Hitung Mundur dan Kalender Bulan tidak diubah. Menu Pasang Widget memuat 5 widget. Pratinjau: koreksi-2026-12/pratinjau_widget.png.
- Kotlin lolos uji kompilasi; 78 test lolos; belum diuji di HP.

## v1.0.61+62: ketuk widget = sisa waktu shalat (16 Des 2026)
- Permintaan alfin: widget diketuk tidak lagi membuka aplikasi, tetapi menampilkan pesan singkat (Toast) berapa lama lagi waktu shalat berikutnya, mis. "Ashar kurang 1 jam 23 menit lagi (14:52 WIB)". Berlaku untuk semua 5 widget (WidgetKetukReceiver; data dari harian_data, waktu berikutnya dari 8 waktu termasuk Imsak/Terbit/Dhuha). Tombol roda gigi di Jadwal Shalat tetap membuka pengaturan widget. Aplikasi dibuka dari ikonnya.

## v1.0.62+63: widget terpotong di HP pengguna (17 Des 2026)
- Tangkapan layar dari alfin: di Jadwal Shalat daftar waktu terpotong (hanya separuh huruf tampak) dan judul "Jadwa..."; di Kalender & Hitung Mundur baris Hijriyah bertumpuk dengan judul hitung mundur.
- Akar: (1) ukuran tinggi widget diambil dari MAX_HEIGHT yang di sebagian launcher lebih besar dari tinggi sebenarnya; (2) ukuran huruf sistem (font scale) tidak diperhitungkan; (3) baris jadwal & bagian hitung mundur memakai layout_weight sehingga dipaksa mengecil saat ruang kurang.
- Perbaikan: SkalaWidget.ukuran memakai tinggi terkecil (MIN/MAX_HEIGHT) dan memperhitungkan font scale; skala huruf dihitung dari tinggi isi sebenarnya. Jadwal Shalat menghitung jumlah baris yang muat (baris tinggi tetap, mulai dari waktu berikutnya; bila kurang dari 2 baris, daftar disembunyikan), logo disembunyikan bila widget sempit. Kalender & Hitung Mundur tanpa weight; bila tidak muat, bagian hitung mundur disembunyikan. Jam (mode satu jam) & Kalender Bulan diberi tinggi dasar yang benar.
- Hitung mundur "5.57.25" pada 05:32 sudah benar (Terbit sudah lewat, Dhuhur sekitar 11:29).

## v1.0.63+64: label WIS/WIB sejajar angka jam (17 Des 2026)
- alfin: tulisan "WIS" di widget Jam turun di bawah-kanan angka. Penyebab: label diberi layout_gravity bottom terhadap kolom setinggi widget. Kini jam + label dibungkus LinearLayout horizontal baselineAligned (tanpa gravity tengah), sehingga "WIS" duduk sejajar garis dasar angka jam ("08:36 WIS").

## v1.0.64+65: hari libur nasional & cuti bersama (17 Des 2026)
- alfin: hari libur nasional belum ada di kalender. Kini ditambahkan dari SKB 3 Menteri (Menag, Menaker, MenPANRB) untuk 2025, 2026 dan 2027 (lib/services/libur_nasional.dart).
  - 2025: SKB 1017/2024 + perubahan SKB 933/2025 (18 Agustus 2025 cuti bersama).
  - 2026: SKB 1497/2025, 2/2025, 5/2025; Idulfitri 21–22 Maret sesuai sidang isbat 1 Syawal 1447 H.
  - 2027: SKB 1205/2026, 3/2026, 2/2026 (15 Sep 2026): 18 hari libur nasional + 8 hari cuti bersama.
- Tampilan: tanggal libur nasional berangka merah seperti Ahad dengan latar merah tipis; cuti bersama hanya latar merah tipis (warna angka tetap). Berlaku di Kalender penuh, kalender Beranda, dan widget Kalender Bulan & Kalender/Tanggal (libur nasional merah).
- Ketuk tanggal: nama libur tampil di lembar detail ("Libur Nasional: ..." / "Cuti Bersama ..."). Di bawah kalender ada daftar libur bulan itu; tahun tanpa data menampilkan "belum tersedia (menunggu SKB 3 Menteri)".
- Pembaruan tahunan: tambahkan tanggal tahun baru di libur_nasional.dart (dan tahunTersedia) setelah SKB terbit (biasanya September–Oktober). Bila sidang isbat menggeser Idulfitri/Iduladha dari SKB, tanggal di file ini perlu disesuaikan.

## v1.0.65+66: suara pengumuman waktu shalat & saran widget (18 Des 2026)
Masukan alfin: banyak pengguna menyukai widget dan pemberitahuan aplikasi Digital Falak, yang bawaannya hanya suara pengumuman pendek ("waktunya sholat Dzuhur", "matahari telah terbit", "masuk waktu Dhuha"). alfin memilih: suara mesin (TTS) dulu, diganti rekaman nanti; dan menyetujui saran widget.

**Pemberitahuan waktu shalat**
- Kini 8 waktu (Imsak, Subuh, Terbit, Dhuha, Dzuhur, Ashar, Maghrib, Isya'), masing-masing bisa diatur: Pengumuman (bawaan), Adzan penuh (hanya shalat fardhu), Nada HP, atau Mati. Bawaan Imsak = Mati (relevan terutama di Ramadhan), lainnya Pengumuman. Pengaturan di layar Notifikasi Adzan (ikon lonceng), dengan tombol ▶ contoh per waktu.
- Kalimat: "Waktu imsak telah tiba", "Waktunya sholat Subuh", "Matahari telah terbit", "Masuk waktu Dhuha", "Waktunya sholat Dzuhur/Ashar/Maghrib/Isya". Diucapkan dua kali dengan jeda singkat.
- Android: AdzanService menerima "ucapan". Bila file rekaman `res/raw/pengumuman_<waktu>.mp3` ada, rekaman diputar; bila belum, diucapkan TextToSpeech bahasa Indonesia (Locale id-ID) bawaan HP. Bila HP tidak punya suara Indonesia, diganti nada notifikasi. Manifest diberi `<queries>` TTS_SERVICE (wajib Android 11+).
- **Mengganti ke rekaman**: taruh 8 file di `android_adzan/` dengan nama pengumuman_imsak.mp3, pengumuman_subuh.mp3, pengumuman_terbit.mp3, pengumuman_dhuha.mp3, pengumuman_dzuhur.mp3, pengumuman_ashar.mp3, pengumuman_maghrib.mp3, pengumuman_isya.mp3. Tanpa ubah kode (keep.xml sudah memuat @raw/pengumuman_*).
- **Perbaikan bug**: daftar waktu adzan lama memakai "Dzuhur" padahal HisabService menamainya "Dhuhur", sehingga adzan Dzuhur tidak pernah terjadwal. Kini dicocokkan dengan nama dari HisabService.
- Layar sambutan (izin notifikasi) menjelaskan suara pengumuman. iPhone: pengumuman memakai nada notifikasi standar.

**Widget**
- Widget ke-6 **Shalat Berikutnya (kecil)** (WidgetRingkasProvider), bawaan 2x1, bisa dikecilkan sampai 1 sel tinggi: "Ashar 14:52 WIB" + hitung mundur. Bila dibesarkan (±2x2) tampil juga hari pasaran, tanggal, dan lokasi. Bisa memakai waktu daerah atau Istiwa' (pengaturan widget). Ada di menu Pasang Widget. Pratinjau: android_widget_preview/widget_preview_ringkas.png.
- Widget **Tanggal** dan **Kalender & Hitung Mundur** menampilkan nama hari libur nasional / cuti bersama hari itu (baris merah, tersembunyi bila bukan hari libur).
- Data harian widget (`harian_data`) diperpanjang dari 35 menjadi 100 hari, dan tiap baris diberi kolom ke-6 = nama libur. Widget tetap benar sekitar 3 bulan walau aplikasi tidak dibuka (lokasi baru tetap butuh aplikasi dibuka). Hitungan 100 hari ±0,1 detik.
- Widget ke-7 **Jadwal Shalat 2 Kolom** (WidgetDuaKolomProvider, 4x3): masukan pengguna tablet via alfin (tangkapan layar widget v1.0.56-59: "tatanane gak nrecel, 2 tempat kanan kiri, lebih fresh"). Keputusan alfin: widget terpisah gaya lama; Jadwal Shalat satu kolom tidak diubah. Isi: "Shalat berikutnya • lokasi", nama & jam shalat fardhu berikutnya, judul + hitung mundur di kanan, tanggal Masehi/Hijriyah (+ nama libur), jadwal 8 waktu dua kolom (Imsak-Dhuha | Dzuhur-Isya'), waktu berikutnya disorot, footer Lajnah Falakiyah. Bawaan latar putih penuh dan TIDAK ikut bawaan latar global (bisa diubah di pengaturan widget). Baris tinggi tetap (tanpa layout_weight) agar tidak terpotong; bila widget pendek, daftar lalu tanggal disembunyikan. Pratinjau: android_widget_preview/widget_preview_dua.png.
- Kotlin (widget + pemutar adzan/TTS) lolos uji kompilasi (kotlinc 2.0 + android-all API 34 + stub); 83 test lolos. Belum diuji di HP.

## v1.0.67+68: validasi Ephemeris & Tashil "Terlalu Lambat" (18 Des 2026)
- Tashil: kesimpulan awal bulan (Belum Ijtimak / Terlalu Lambat / awal bulan)
  dipindah dari layar ke `TashilulAmtsilahAdapter.kesimpulan()` + unit test
  `test/tashil_kesimpulan_test.dart`. Pilihan 30 Rajab & Sya'ban 1448 ->
  Terlalu Lambat; awal bulan Jumat 11 Des 2026 (istikmal, elongasi Tashil
  6,39° < 6,4°) & Sabtu 9 Jan 2027.
- Mode Otomatis kini memilih ghurub pertama setelah ijtimak (dulu tanggal
  "optimal" mendarat di Belum Ijtimak/Terlalu Lambat pada 86 dari 252 bulan
  1440-1460 H di Lirboyo). Label tombol: "Otomatis (28)" dst.
- Ephemeris: tinggi hilal divalidasi thd Kemenag, lihat EPHEMERIS_CATATAN.md.
- Keputusan alfin 18 Des: kriteria MABIMS memakai tinggi versi Kemenag
  (pusat toposentrik + refraksi, tanpa SD & dip). Kartu Hisab menampilkan
  "Tinggi versi Kemenag (kriteria MABIMS)"; elongasi diberi (topo)/(geo).

## v1.0.68+69: pengingat puasa sunnah & hari besar Islam (18 Des 2026)
Permintaan alfin (poin 5): notifikasi opsional pengingat hari besar Islam dan puasa sunnah, memakai kalender Hijriyah aplikasi.

- Layar baru **Pengingat Puasa & Hari Besar** (lib/screens/pengingat_ibadah_screen.dart). Dibuka dari layar Notifikasi Adzan (ikon lonceng di Beranda) atau ikon lonceng di Kalender. Bawaan MATI; saat dinyalakan meminta izin notifikasi.
- Pilihan puasa sunnah: Senin & Kamis (bawaan mati), Ayyamul Bidh 13-15, Tasu'a & Asyura (9-10 Muharram), 6 hari Syawal (mulai 2 Syawal), awal Dzulhijjah 1-7 (bawaan mati), Tarwiyah & Arafah (8-9 Dzulhijjah).
- Pilihan hari besar: Tahun Baru Islam, Maulid Nabi, Isra' Mi'raj, malam Nisfu Sya'ban, awal Ramadhan, Nuzulul Qur'an, 10 malam terakhir Ramadhan (malam 21), Idul Fitri (malam takbiran), Idul Adha + hari tasyrik (haram puasa).
- Tidak ada pengingat puasa sunnah di bulan Ramadhan dan pada hari haram puasa (1 Syawal, 10-13 Dzulhijjah); Ayyamul Bidh 13 Dzulhijjah dilewati.
- Waktu: malam sebelumnya, bawaan 20.00 (bisa diubah), karena malam mendahului siang dalam penanggalan Hijriah dan niat dipasang malam hari. Pilihan tambahan: pengingat sahur (bawaan 03.00) pada hari puasa sunnah. Beberapa acara pada hari yang sama digabung dalam satu notifikasi.
- Tanggal Hijriah dari HijriService (metode & kriteria aktif, lokasi Beranda). Untuk awal Ramadhan, Syawal dan 8-11 Dzulhijjah isi notifikasi menambahkan "perkiraan hisab, ikuti penetapan resmi (sidang isbat)".
- Dijadwalkan 60 hari ke depan (iPhone: 12 terdekat karena batas 64 notifikasi), diperbarui setiap Beranda menghitung waktu shalat, setiap pengaturan diubah, dan setelah kriteria di Kalender diganti. Layar pengaturan menampilkan 8 jadwal terdekat sebagai pratinjau + tombol contoh notifikasi.
- Kode: lib/services/pengingat_ibadah_service.dart (aturan acara di `acaraPada`, mudah ditambah). Id notifikasi 2.100.000.000-an, tidak bentrok dengan adzan (< 1 miliar) dan kegiatan (1-2 miliar). Uji: test/pengingat_ibadah_test.dart. Belum diuji di HP.

## v1.0.69+70: jarak jam dan tanggal widget Jam dirapatkan (19 Des 2026)
Catatan alfin (tangkapan layar widget Jam dibanding widget Digital Falak): "Jarak jam dan tulisan terlalu lebar".

- Penyebab: baris angka jam di widget **Jam** memakai `layout_weight=1` sehingga mengisi seluruh tinggi widget dan angka jam berada di tengahnya; tanggal & lokasi terdorong ke tepi bawah. Makin tinggi widget, makin lebar jaraknya.
- Perbaikan (tool_android/widget_android.py, layout `widget_jam`): baris jam kini `wrap_content`, sehingga jam, tanggal dan lokasi menjadi satu tumpukan rapat di tengah widget seperti widget Digital Falak. Padding huruf tanggal & lokasi dibuang (`includeFontPadding=false`), jarak antarbaris 1-2 dp. Berlaku juga untuk varian bayangan dan mode WIB + Istiwa' berdampingan.
- Catatan alfin berikutnya: "tulisan WIS kurang lurus dengan angka jam". Perataan baseline dua TextView (v1.0.63) masih meleset beberapa piksel di HP. Kini tulisan zona (WIS/WIB/WITA/WIT) ditulis di dalam TextClock yang sama dengan angka jam, berupa pola "HH:mm 'WIS'" dengan huruf zona diperkecil (RelativeSizeSpan, rasio 18/60 atau 11/30 seperti ukuran label lama). Karena satu baris teks, garis dasarnya pasti sama. Zona dikutip agar huruf A di WITA tidak dibaca sebagai AM/PM; DateFormat Android hanya menghapus tanda kutip sehingga span tetap menempel (dicek dari kode DateFormat/TextClock android-all 14). TextView label_wib/label_istiwa disembunyikan.
- Ukuran huruf dan isi tidak berubah. Widget yang sudah terpasang ikut berubah setelah aplikasi diperbarui (tak perlu pasang ulang). Belum diuji di HP.

## v1.0.70+71: suara pengumuman diganti suara santri (laki-laki) (20 Des 2026)
Catatan alfin: "Notifikasi suara cewek. Kurang elegan. Ganti suara santri".

- Pengumuman waktu shalat (mode Pengumuman) kini memilih suara **laki-laki** mesin suara Google bahasa Indonesia: `id-id-x-ide` (Suara laki-laki 1) lalu `id-id-x-dfz` (Suara laki-laki 2). Suara wanita Google: idc, idd, gft. Sumber pemetaan: daftar suara readium/speech (json/id.json).
- Urutan pilihan: suara pria yang sudah terpasang di HP (offline) > suara pria daring bila ada internet > mesin lain yang menamai suaranya "male"/"pria". Bila HP tidak punya suara pria sama sekali, suara bawaan direndahkan nadanya (pitch 0,72) agar lebih berat. Tempo sedikit diperlambat (0,85) supaya lebih tenang.
- Izin ACCESS_NETWORK_STATE ditambahkan (izin biasa, tanpa dialog) untuk cek internet sebelum memakai suara daring, agar pengumuman tidak bisu saat offline.
- Keterangan di layar Notifikasi Adzan: bila masih terdengar suara wanita, unduh data suara Indonesia di Setelan HP > Text-to-speech > Google > Instal data suara > Indonesia.
- Rekaman suara santri asli tetap bisa dipasang nanti: taruh android_adzan/pengumuman_{imsak,subuh,terbit,dhuha,dzuhur,ashar,maghrib,isya}.mp3, otomatis dipakai menggantikan mesin suara.
- Kode: tool_android/adzan_android.py (`pilihSuaraPria`). Lolos kompilasi Kotlin lokal (kotlinc 2.0.21 + android-all 14). Belum diuji di HP.

## v1.0.71+72: tanggal Hijriah kosong di layar Kalender (23 Des 2026)
Laporan pengguna lewat alfin: kalender Beranda menampilkan tanggal Hijriah, tetapi layar Kalender penuh hanya Masehi dan pasaran.

- Penyebab: layar Kalender memanggil GPS sendiri tanpa cadangan. Saat GPS lambat, gagal atau mati, lokasinya kosong sehingga tanggal Hijriah tidak dihitung. Kalender Beranda memakai LokasiCacheService yang punya cadangan titik terakhir.
- Perbaikan (lib/screens/hijri_calendar_screen.dart): layar Kalender memakai LokasiCacheService juga. Lokasi terakhir langsung dipakai saat dibuka (`lokasiSeketika`), lalu diperbarui bila GPS berhasil. Lokasi yang dipilih khusus untuk Kalender tetap didahulukan.
- Lokasi pilihan tanpa data zona waktu kini memakai zona waktu HP (dulu juga membuat Hijriah kosong).
- Uji: test/kalender_hijriah_lokasi_test.dart. Belum diuji di HP.
