# Metode Ephemeris (metode hisab ke-5)

## Ringkas
- Tab ke-5 "Ephemeris" di Hisab Awal Bulan: PROSEDUR Ephemeris Hisab Rukyat
  (Kemenag RI; cf. Muhyiddin Khazin) dijalankan di atas tabel data per jam.
- Data: `assets/data/ephemeris/<tahun>.csv` (2020-2050, +-3,2 MB total),
  disusun dari JPL DE421 (NASA/JPL) dgn KOLOM & SATUAN buku Ephemeris.
  **Bukan** salinan buku Ephemeris Kemenag (pengguna tidak punya bukunya;
  keputusan: opsi "susun sendiri dari data JPL"). Kalau kelak ada tabel asli,
  isi file tahun yg sama dgn kolom yg sama -- kode tidak perlu diubah.
- Kode: `lib/services/hisab_ephemeris_service.dart`.
- Generator data: `tools/ephemeris/generate_ephemeris.py`
  (`pip install skyfield skyfield-data`; `python3 generate_ephemeris.py 2020 2050 ../../assets/data/ephemeris`).
- Rujukan Python prosedur (rumus identik dgn Dart): `tools/ephemeris/hisab_ephemeris_ref.py`.
- Unit test: `test/hisab_ephemeris_service_test.dart` (angka dari rujukan Python).

## Isi data
Per ijtimak: 2 hari UT (hari ijtimak D & D+1), jam 0-23 UT. Kolom:
Matahari elm, elb, ars, dks, r (AU), sds, eps, eot (jam);
Bulan alb, alt, arm, dkm, hp, sdm, abl, fib (0-1). Sudut dlm derajat desimal.
- Bujur/lintang: ekliptika sejati tanggal itu (nutasi + aberasi), apparent.
- EoT = (GAST - ARo + 12j) - UT. HP = asin(6378,14/jarak). SD bulan =
  358473400"/jarak km (Meeus). SD matahari = 959,63"/R. FIB dari sudut fase.

## Prosedur (sama di Dart & Python)
1. Ijtimak: jam X = FIB terkecil; ijtimak = X + (ELM-ALB)/(SB-SM).
2. Ghurub: h0 = -(SD matahari + 34'30" + 1,76'√elevasi); cos t0 = -tanφ tanδ
   + sin h0/cosφ/cosδ; ghurub = 12 - e + t0/15 + (λzona-λ)/15; iterasi.
3. Saat ghurub (interpolasi A-(A-B)C/I): tb = ARo-ARb+t0; h hakiki; h' = h -
   HP cos h; mar'i = h' + SD bulan + refraksi Bennett + dip.
4. Elongasi geosentrik, azimut "dari Barat, + Utara", lama hilal = mar'i/15,
   nurul hilal -- konvensi sama dgn 4 metode lain.

## Validasi (data resmi Kemenag, Ramadan 1447 H, 17 Feb 2026)
| Besaran | Ephemeris (DE421) | Kemenag |
|---|---|---|
| Ijtimak | 19:01:09 WIB | 19.01 WIB |
| Ghurub Jakarta Pusat | 18:15:20 | 18:15:17 |
| Elongasi Banda Aceh | 0°56'23" | 0°56'23" |
| Elongasi Jayapura | 1°53'38" | 1°53'36" |
Elongasi Mataram 1,207° (BMKG Mataram 1,208°).

## Validasi tinggi hilal (18 Des 2026, v1.0.67+68)
Data Kemenag (rentang se-Indonesia, rilis sidang isbat) dibandingkan dgn
beberapa konvensi tinggi. Yg COCOK: **pusat bulan toposentrik + refraksi
(Bennett), elevasi 0, tanpa semidiameter & tanpa dip** ("versi Kemenag").
| Bulan | Kemenag | Ephemeris versi Kemenag | Tinggi mar'i aplikasi |
|---|---|---|---|
| Syawal 1447, maks (Sabang) | 3°07'52" (3,131°) | 3,135° | 3,389° |
| Syawal 1447, min | 0°54'27" (0,908°) | 0,95° (Merauke/Sota) | 1,18° |
| Zulhijah 1447, maks (Sabang) | 6,95° | 6,950° | 7,224° |
| Zulhijah 1447, min | 3,29° | 3,290° (Sota, Merauke) | 3,55° |
| Elongasi Syawal / Zulhijah | 4,54-6,10 / 8,91-10,62 | 4,54-6,10 / 8,90-10,62 | sama |
- Ramadan 1447 (hilal di bawah ufuk, -2°24'43" s.d. -0°55'41") TIDAK cocok dgn
  konvensi mana pun; refraksi di bawah ufuk tak baku, tak berpengaruh ke kriteria.
- Kesimpulan: tinggi mar'i aplikasi (piringan atas + refraksi + dip) lebih
  tinggi +0,23-0,27° (elevasi 0) s.d. ~+0,5° (Lirboyo 70 m) dari angka
  Kemenag. Selisih = semidiameter bulan (~0,25°) + dip (0,0293√elevasi).
  Berlaku juga utk Meeus/As-Syahru (koreksiHakikiKeMarI, konvensi sama).
- Dampak 1447-1448 H (Sabang & Lirboyo): TIDAK ada bulan yg keputusan
  MABIMS-nya berubah (bulan yg tinggi di sekitar 3° gagal di elongasi).
- Skrip: `tools/ephemeris/validasi_kemenag.py`.
### Keputusan alfin 18 Des 2026: kriteria MABIMS pakai tinggi versi Kemenag
- `HasilHisabDetail.tinggiHilalKemenag` (semua metode; Ephemeris pakai HP
  tabel, lainnya `tinggiKemenagDariHakiki`). `cekKriteriaImkanRukyat` menilai
  MABIMS dgn tinggi ini; Irtifa 2° tetap tinggi mar'i. Tinggi mar'i tetap
  ditampilkan. Label elongasi: "Mar'i (topo)" & "Hakiki (geo)".
- Dampak 1440-1460 H (Meeus): Lirboyo Zulhijah 1449 & 1455; Sabang Jumadil
  Akhir 1454 & 1455 jadi istikmal.

- Sumber: Syawal 1447 investortrust.id & cnnindonesia.com (19 Mar 2026);
  Zulhijah 1447 idxchannel.com (17 Mei 2026); Ramadan 1447 antaranews (17 Feb 2026).

## Belum dikerjakan
- Belum dikompilasi (tidak ada Flutter di sesi pembuatan) -> `flutter analyze`
  & `flutter test test/hisab_ephemeris_service_test.dart`.

## Tabel Ijtimak
`tabel_ijtimak_screen.dart`: kolom ke-5 "Ephemeris" (tinggi mar'i, elongasi,
status MABIMS, jam ijtimak WIB milik metode ini). Data per tahun dimuat saat
baris dibangun; selama memuat atau di luar 2020-2050 kolom ini tidak muncul,
4 metode lain tetap tampil.
