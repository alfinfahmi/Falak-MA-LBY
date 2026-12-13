import '../services/gps_helper.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/kecamatan_model.dart';
import '../services/lokasi_pilihan_service.dart';
import '../services/hijri_service.dart';
import '../services/as_syahru_service.dart';
import '../services/meeus_hisab_service.dart';
import '../services/meeus_presisi_tinggi_service.dart';
import '../services/tashilul_amtsilah_adapter.dart';
import '../services/hisab_ephemeris_service.dart';
import '../services/hisab_detail.dart';
import '../services/reverse_geocode_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/watermark_footer.dart';
import '../widgets/home_button.dart';
import '../widgets/location_picker_sheet.dart';

/// Laporan hisab awal bulan -- menampilkan hasil DUA metode (Jean Meeus &
/// As-Syahru) berdampingan lewat tab, supaya pengguna bisa memilih atau
/// membandingkan. Desain kartu modern, bukan tabel formal tradisional --
/// tapi seluruh detail isi laporan tradisional (Markaz, data matahari &
/// bulan, tinggi hilal Hakiki/Mar'i, elongasi, azimut, ghurub, keadaan
/// hilal, arah rukyat, kesimpulan) tetap tercakup lengkap.
///
/// SENGAJA dirancang supaya metode hisab lain yang mungkin ditambahkan ke
/// depannya tinggal ditambahkan sebagai tab baru -- lihat `_metodeList`.
class HisabAwalBulanScreen extends StatefulWidget {
  const HisabAwalBulanScreen({super.key});

  @override
  State<HisabAwalBulanScreen> createState() => _HisabAwalBulanScreenState();
}

class _HisabAwalBulanScreenState extends State<HisabAwalBulanScreen> with SingleTickerProviderStateMixin {
  KecamatanModel? _lokasi;
  bool _memuatLokasi = false;
  bool _tashilulSiap = false;
  int? _tashilulTanggalHisabManual; // null = otomatis (cariTanggalHisabOptimal)
  final _tahunHController = TextEditingController(text: '1448');
  int _bulanHDipilih = 4;
  /// Kriteria imkan rukyat utk layar ini. Awalnya = pengaturan aplikasi
  /// (HijriService.kriteriaAktif); mengubahnya di sini HANYA berlaku di
  /// layar Hisab (utk membandingkan), tidak mengubah pengaturan global.
  KriteriaImkanRukyat _kriteria = HijriService.kriteriaAktif;
  late TabController _tabController;

  /// Daftar metode yang tersedia -- tambahkan entri baru di sini kalau
  /// nanti ada metode hisab lain, tab baru otomatis muncul tanpa perlu
  /// ubah struktur layar ini.
  ///
  /// `cariIjtimakSendiri` OPSIONAL: kalau metode itu punya cara sendiri
  /// menghitung waktu ijtimak (seperti Jean Meeus lewat algoritma Bab 49
  /// yang tervalidasi terpisah), isi di sini supaya ijtimak yang
  /// ditampilkan benar-benar milik metode itu sendiri -- bukan ikut
  /// waktu ijtimak bersama dari HijriService. Kalau null (seperti
  /// As-Syahru saat ini), dipakai waktu ijtimak bersama sebagai fallback
  /// karena kami belum punya sumber tervalidasi untuk ijtimak khas
  /// As-Syahru sendiri.
  static final _metodeList = <(
    String label,
    HasilHisabDetail Function({
      required DateTime ijtimakUtc,
      required double lat,
      required double lng,
      required double elevasiM,
      required int utcOffset,
    }),
    DateTime Function({required int tahunH, required int bulanH})?,
  )>[
    // Urutan tab (permintaan pengguna): Tashilul, As-Syahru, Ephemeris,
    // baru metode Meeus.
    ('Tashilul Amtsilah', TashilulAmtsilahAdapter.hitung, null),
    ('As-Syahru', AsSyahruService.hitung, AsSyahruService.cariIjtimakUtc),
    // Prosedur Ephemeris Hisab Rukyat di atas tabel per jam format Ephemeris
    // (data JPL DE421, 2020-2050) -- lihat HisabEphemerisService.
    ('Ephemeris', HisabEphemerisService.hitung, HisabEphemerisService.cariIjtimakUtc),
    ('Jean Meeus', MeeusHisabService.hitung, MeeusHisabService.cariIjtimakUtc),
    ('Meeus Presisi Tinggi', MeeusPresisiTinggiService.hitung, MeeusPresisiTinggiService.cariIjtimakUtc),
  ];

  static const _namaBulanHijriah = {
    1: 'Muharram', 2: 'Safar', 3: 'Rabiul Awal', 4: 'Rabiul Akhir',
    5: 'Jumadil Ula', 6: 'Jumadil Tsani', 7: 'Rajab', 8: "Sya'ban",
    9: 'Ramadhan', 10: 'Syawal', 11: "Dzulqa'dah", 12: 'Dzulhijjah',
  };
  static const _namaHariLengkap = {1: 'Senin', 2: 'Selasa', 3: 'Rabu', 4: 'Kamis', 5: 'Jumat', 6: 'Sabtu', 7: 'Ahad'};
  static const _namaBulanMasehi = {
    1: 'Januari', 2: 'Februari', 3: 'Maret', 4: 'April', 5: 'Mei', 6: 'Juni',
    7: 'Juli', 8: 'Agustus', 9: 'September', 10: 'Oktober', 11: 'November', 12: 'Desember',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _metodeList.length, vsync: this);
    _muatLokasiAwal();
    _muatTashilul();
  }

  Future<void> _muatTashilul() async {
    try {
      await TashilulAmtsilahAdapter.muatData();
    } catch (_) {
      // Diamkan -- kalau gagal, tab Tashilul akan gagal render dgn pesan
      // error Flutter standar saat dicoba, tapi 3 metode lain tetap jalan.
    } finally {
      if (mounted) setState(() => _tashilulSiap = true);
    }
  }

  @override
  void dispose() {
    _tahunHController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  /// Lokasi/markaz pilihan terakhir (tersimpan) dipakai lagi; kalau tidak
  /// ada, pakai GPS.
  Future<void> _muatLokasiAwal() async {
    final tersimpan = await LokasiPilihanService.instance.ambil(LokasiPilihanService.menuHisab);
    if (tersimpan == null) return _muatLokasiDariGps();
    if (mounted) _terapkanLokasi(tersimpan);
  }

  void _terapkanLokasi(KecamatanModel lokasi) {
    final hijriSekarang = HijriService.instance.konversi(
      DateTime.now(), lat: lokasi.lat, lng: lokasi.lng, utcOffset: lokasi.utcOffset ?? 7,
      elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
    );
    setState(() {
      _lokasi = lokasi;
      _tahunHController.text =
          (hijriSekarang.bulanH == 12 ? hijriSekarang.tahunH + 1 : hijriSekarang.tahunH).toString();
      _bulanHDipilih = hijriSekarang.bulanH == 12 ? 1 : hijriSekarang.bulanH + 1;
    });
  }

  Future<void> _muatLokasiDariGps() async {
    setState(() => _memuatLokasi = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      if (!await Geolocator.isLocationServiceEnabled()) return;

      final pos = await ambilPosisiGps();
      final utcOffsetJam = DateTime.now().timeZoneOffset.inHours;
      final namaZona = switch (utcOffsetJam) {
        7 => 'WIB', 8 => 'WITA', 9 => 'WIT',
        _ => 'UTC${utcOffsetJam >= 0 ? '+' : ''}$utcOffsetJam',
      };
      final lokasi = await lengkapiInfoLokasiGps(
        lat: pos.latitude, lng: pos.longitude,
        elevasiM: pos.altitude > 0 ? pos.altitude.round() : 0,
        zonaWaktu: namaZona, utcOffset: utcOffsetJam,
      );
      if (mounted) {
        final hijriSekarang = HijriService.instance.konversi(
          DateTime.now(), lat: lokasi.lat, lng: lokasi.lng, utcOffset: lokasi.utcOffset!,
          elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        );
        setState(() {
          _lokasi = lokasi;
          _tahunHController.text =
              (hijriSekarang.bulanH == 12 ? hijriSekarang.tahunH + 1 : hijriSekarang.tahunH).toString();
          _bulanHDipilih = hijriSekarang.bulanH == 12 ? 1 : hijriSekarang.bulanH + 1;
        });
      }
    } catch (_) {
      // Diamkan -- pengguna tetap bisa pilih lokasi manual.
    } finally {
      if (mounted) setState(() => _memuatLokasi = false);
    }
  }

  Future<void> _gantiLokasi() async {
    final terpilih = await LocationPickerSheet.show(context, judul: 'Pilih Lokasi/Markaz Rukyah');
    if (terpilih == kPilihGpsSentinel) {
      await LokasiPilihanService.instance.hapus(LokasiPilihanService.menuHisab);
      await _muatLokasiDariGps();
    } else if (terpilih is KecamatanModel) {
      await LokasiPilihanService.instance.simpan(LokasiPilihanService.menuHisab, terpilih);
      setState(() => _lokasi = terpilih);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? AppColors.backgroundDark : const Color(0xFFF6F8F7),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
        title: const Text('Hisab Awal Bulan'),
        actions: [HomeButton()],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AppColors.gold,
          // 5 metode -- digulir supaya nama tab tidak terpotong di HP.
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: _metodeList.map((m) => Tab(text: m.$1)).toList(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildBarisKontrol(),
            Expanded(
              child: (_lokasi == null || _lokasi!.utcOffset == null)
                  ? Center(
                      child: Text(
                        _memuatLokasi ? 'Mengambil lokasi...' : 'Pilih lokasi dahulu untuk menghitung.',
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    )
                  : !_tashilulSiap
                      ? const Center(child: CircularProgressIndicator())
                      : (int.tryParse(_tahunHController.text) == null)
                      ? Center(child: Text('Isi Tahun H yang valid.', style: TextStyle(color: Colors.grey.shade500)))
                      : TabBarView(
                          controller: _tabController,
                          children: _metodeList.map((m) => _buildIsiMetode(m.$2, m.$3, namaMetode: m.$1)).toList(),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarisKontrol() {
    return Container(
      color: AppColors.emerald,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 15, color: Colors.white70),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _lokasi != null ? _lokasi!.kecamatan : 'Lokasi belum tersedia',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Colors.white),
                ),
              ),
              TextButton(
                onPressed: _memuatLokasi ? null : _gantiLokasi,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero, foregroundColor: AppColors.gold,
                ),
                child: const Text('Ganti Lokasi', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _tahunHController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Tahun H',
                    labelStyle: const TextStyle(color: Colors.white70, fontSize: 11),
                    floatingLabelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                    isDense: true,
                    // Matikan isian bawaan tema (abu terang di mode terang)
                    // -- teks putih tidak terlihat di atasnya.
                    filled: false,
                    enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.white38)),
                    focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.gold)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _bulanHDipilih,
                  dropdownColor: AppColors.primaryLight,
                  iconEnabledColor: Colors.white70,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Bulan',
                    labelStyle: TextStyle(color: Colors.white70, fontSize: 11),
                    floatingLabelStyle: TextStyle(color: Colors.white, fontSize: 11),
                    isDense: true,
                    filled: false,
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white38)),
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.gold)),
                  ),
                  items: _namaBulanHijriah.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setState(() => _bulanHDipilih = v ?? _bulanHDipilih),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<KriteriaImkanRukyat>(
            initialValue: _kriteria,
            isExpanded: true,
            dropdownColor: AppColors.primaryLight,
            iconEnabledColor: Colors.white70,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'Kriteria Imkan Rukyat',
              labelStyle: TextStyle(color: Colors.white70, fontSize: 11),
              floatingLabelStyle: TextStyle(color: Colors.white, fontSize: 11),
              isDense: true,
              filled: false,
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white38)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.gold)),
            ),
            items: KriteriaImkanRukyat.values
                .map((k) => DropdownMenuItem(value: k, child: Text(k.label, overflow: TextOverflow.ellipsis)))
                .toList(),
            onChanged: (v) => setState(() => _kriteria = v ?? _kriteria),
          ),
        ],
      ),
    );
  }

  Widget _buildIsiMetode(
    HasilHisabDetail Function({
      required DateTime ijtimakUtc,
      required double lat,
      required double lng,
      required double elevasiM,
      required int utcOffset,
    }) fungsiHitung,
    DateTime Function({required int tahunH, required int bulanH})? cariIjtimakSendiri, {
    required String namaMetode,
  }) {
    final lokasi = _lokasi!;
    final tahunH = int.parse(_tahunHController.text);
    final bulanH = _bulanHDipilih;

    // Ephemeris: data per jam dimuat per tahun (aset ~100 KB/tahun) saat
    // tab ini dibuka. Selama memuat -> spinner; di luar 2020-2050 -> pesan.
    if (namaMetode == 'Ephemeris') {
      switch (HisabEphemerisService.statusData(tahunH: tahunH, bulanH: bulanH)) {
        case StatusDataEphemeris.memuat:
          HisabEphemerisService.muatUntukBulan(tahunH: tahunH, bulanH: bulanH).then((_) {
            if (mounted) setState(() {});
          });
          return const Center(child: CircularProgressIndicator());
        case StatusDataEphemeris.tidakTersedia:
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Data Ephemeris hanya tersedia untuk ijtimak tahun '
                '${HisabEphemerisService.tahunAwal}\u2013${HisabEphemerisService.tahunAkhir} M.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade500),
              ),
            ),
          );
        case StatusDataEphemeris.siap:
          break;
      }
    }

    final awal = HijriService.tentukanAwalBulan(
      tahunH: tahunH, bulanH: bulanH, lat: lokasi.lat, lng: lokasi.lng,
      utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
    );
    // Kalau metode ini punya cara sendiri menghitung ijtimak (mis. Jean
    // Meeus lewat algoritma Bab 49 tervalidasi terpisah), pakai itu --
    // supaya waktu ijtimak yang ditampilkan benar-benar milik metode ini,
    // bukan ikut angka bersama dari HijriService.
    // Tashilul Amtsilah: ijtimak MURNI rumus kitab (C + (Z - A) : (F - W)),
    // ikut tanggal hisab yang dipilih -- keputusan alfin 13 Des 2026: "di tab
    // Tashil ijtimak kitab saja". Usia hilal tab ini juga dari ijtimak kitab.
    final ijtimakUtc = namaMetode == 'Tashilul Amtsilah'
        ? TashilulAmtsilahAdapter.cariIjtimakUtc(
            tahunH: tahunH, bulanH: bulanH, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
            tanggalHisabManual: _tashilulTanggalHisabManual,
          )
        : cariIjtimakSendiri != null
            ? cariIjtimakSendiri(tahunH: tahunH, bulanH: bulanH)
            : awal.ijtimak.subtract(Duration(hours: lokasi.utcOffset!));
    final ijtimakLokal = ijtimakUtc.add(Duration(hours: lokasi.utcOffset!));
    // Tashilul Amtsilah: kalau pengguna pilih tanggal hisab manual (bukan
    // "Otomatis"), pakai jalur adapter langsung dgn override -- fungsiHitung
    // generik tdk punya parameter ini (dipakai bersama 4 metode).
    final hasil = namaMetode == 'Tashilul Amtsilah'
        ? TashilulAmtsilahAdapter.hitung(
            ijtimakUtc: ijtimakUtc, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
            tanggalHisabManual: _tashilulTanggalHisabManual,
          )
        : fungsiHitung(
            ijtimakUtc: ijtimakUtc, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
          );

    final bulanSebelumnyaH = bulanH == 1 ? 12 : bulanH - 1;
    // Tashilul Amtsilah: baseline ("hari ijtimak") dihitung memakai
    // tanggalHisab YG SAMA dgn yg dipakai detail hilal di atas (manual
    // ATAU otomatis) -- lihat catatan lengkap di
    // TashilulAmtsilahAdapter.hariIjtimakLokal (meralat pemahaman "malam
    // 29 tetap" sesi sebelumnya yg KELIRU). Metode LAIN (As-Syahru, Jean
    // Meeus, dst) tetap pakai ijtimak bersama spt sebelumnya, krn tdk py
    // konsep "tanggalHisab" ini sama sekali.
    final hariIjtimakSaja = namaMetode == 'Tashilul Amtsilah'
        ? TashilulAmtsilahAdapter.hariIjtimakLokal(
            ijtimakUtc: ijtimakUtc, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
            tanggalHisabManual: _tashilulTanggalHisabManual,
          )
        : DateTime(ijtimakLokal.year, ijtimakLokal.month, ijtimakLokal.day);

    // Tashilul Amtsilah: kalau ghurub di tanggal hisab yg dipilih terjadi
    // SEBELUM ijtimak, aturan +1/+2 (istikmal) TIDAK berlaku -- hilal yg
    // diukur masih bulan lama. Dibandingkan lewat jam dinding lokal (field
    // tahun/bulan/hari/jam) supaya tidak terpengaruh flag isUtc/zona device.
    // Cek bujur (_tashilulSebelumIjtima) tetap dipakai sbg cadangan.
    final ghurubHariHisab = DateTime.utc(hariIjtimakSaja.year, hariIjtimakSaja.month, hariIjtimakSaja.day)
        .add(Duration(seconds: (hasil.ghurubMatahariJam * 3600).round()));
    final ijtimakJamDinding = DateTime.utc(ijtimakLokal.year, ijtimakLokal.month, ijtimakLokal.day,
        ijtimakLokal.hour, ijtimakLokal.minute, ijtimakLokal.second);
    // Usia hilal = ghurub hari hisab - ijtimak (jam dinding lokal). Utk
    // Tashilul, hari hisab bisa beda dgn hari ijtimak (tanggal hisab
    // manual), makanya dihitung lintas hari di sini, bukan dari
    // HasilHisabDetail.usiaHilalJam (yg mengandaikan hari yg sama).
    final usiaHilal = ghurubHariHisab.difference(ijtimakJamDinding).inSeconds / 3600;
    final memenuhiHariHisab = hasil.memenuhiKriteria(_kriteria, usiaHilalJam: usiaHilal);
    final belumIjtimak = namaMetode == 'Tashilul Amtsilah' &&
        (ghurubHariHisab.isBefore(ijtimakJamDinding) || _tashilulSebelumIjtima(hasil));

    // Tashilul: tanggal hisab TERLALU LAMBAT kalau ghurub sehari sebelum
    // hari hisab pun sudah setelah ijtimak (usia hilal >= 24 jam, mis.
    // pilihan 30). Hilal yg diukur di hari hisab itu sudah hilal hari
    // kedua, jadi awal bulan TIDAK boleh dihitung "+1 dari hari hisab".
    // Awal bulan dihitung ulang dari ghurub PERTAMA setelah ijtimak
    // (tanggal hisab dikurangi k hari) -- biasanya hasilnya = "kemarin"
    // dari tanggal yg tadinya tampil.
    HasilHisabDetail? hasilKoreksi;
    DateTime? hariKoreksi;
    int? tanggalKoreksi;
    var memenuhiKoreksi = false;
    if (namaMetode == 'Tashilul Amtsilah' && !belumIjtimak && usiaHilal >= 24) {
      HasilHisabDetail hitungTashil(int t) => TashilulAmtsilahAdapter.hitung(
            ijtimakUtc: ijtimakUtc, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
            tanggalHisabManual: t,
          );
      DateTime hariTashil(int t) => TashilulAmtsilahAdapter.hariIjtimakLokal(
            ijtimakUtc: ijtimakUtc, lat: lokasi.lat, lng: lokasi.lng,
            elevasiM: (lokasi.elevasiM ?? 0).toDouble(), utcOffset: lokasi.utcOffset!,
            tanggalHisabManual: t,
          );
      // Tanggal hisab yg sedang dipakai (juga utk mode Otomatis): diturunkan
      // dari selisih hari terhadap tanggal 30.
      final tanggalDipakai = 30 - hariTashil(30).difference(hariIjtimakSaja).inDays;
      var t = tanggalDipakai - (usiaHilal / 24).floor();
      if (t < 27) t = 27;
      // Pastikan ghurub hari koreksi memang sudah setelah ijtimak.
      while (t < tanggalDipakai) {
        final h = hariTashil(t);
        final ghurub = DateTime.utc(h.year, h.month, h.day)
            .add(Duration(seconds: (hitungTashil(t).ghurubMatahariJam * 3600).round()));
        if (!ghurub.isBefore(ijtimakJamDinding)) break;
        t++;
      }
      if (t < tanggalDipakai) {
        tanggalKoreksi = t;
        hariKoreksi = hariTashil(t);
        hasilKoreksi = hitungTashil(t);
        final gK = DateTime.utc(hariKoreksi.year, hariKoreksi.month, hariKoreksi.day)
            .add(Duration(seconds: (hasilKoreksi.ghurubMatahariJam * 3600).round()));
        memenuhiKoreksi = hasilKoreksi.memenuhiKriteria(_kriteria,
            usiaHilalJam: gK.difference(ijtimakJamDinding).inSeconds / 3600);
      }
    }
    final terlambat = hariKoreksi != null;
    final memenuhi = terlambat ? memenuhiKoreksi : memenuhiHariHisab;
    final hariDasar = hariKoreksi ?? hariIjtimakSaja;
    final tanggal1 = memenuhi
        ? hariDasar.add(const Duration(days: 1))
        : hariDasar.add(const Duration(days: 2));
    final status = belumIjtimak
        ? _StatusHisab.belumIjtimak
        : terlambat
            ? _StatusHisab.terlambat
            : memenuhi
                ? _StatusHisab.terpenuhi
                : _StatusHisab.istikmal;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Center(
        child: ConstrainedBox(
          // Batasi lebar maksimum -- tanpa ini, di layar lebar (desktop)
          // kartu-kartu jadi melebar penuh ke seluruh layar, sulit dibaca.
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (namaMetode == 'Ephemeris')
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: Colors.blue.shade400),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Prosedur Ephemeris Hisab Rukyat, dengan data per jam dari JPL DE421 '
                      '(NASA) yang disusun dalam format tabel Ephemeris -- bukan salinan '
                      'buku Ephemeris Kemenag.',
                      style: TextStyle(fontSize: 11.5, color: Colors.blue.shade400),
                    ),
                  ),
                ],
              ),
            ),
          if (namaMetode == 'Tashilul Amtsilah')
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withOpacity(0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.science_outlined, size: 18, color: Colors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Metode ini masih dalam tahap pengujian (hasil sudah dekat dengan '
                      'rujukan kitab, tapi belum divalidasi seluas 3 metode lain). '
                      'Gunakan sebagai pembanding, bukan sumber utama.',
                      style: TextStyle(fontSize: 11.5, color: Colors.amber.shade800),
                    ),
                  ),
                ],
              ),
            ),
          _tabelKesimpulan(hasil, bulanH, tahunH, tanggal1,
              status: status,
              hariHisab: hariIjtimakSaja,
              bulanSebelumnyaH: bulanSebelumnyaH,
              usiaHilalJam: usiaHilal,
              memenuhiAwalBulan: memenuhi,
              koreksi: hasilKoreksi == null
                  ? null
                  : (hasil: hasilKoreksi, hari: hariKoreksi!, tanggal: tanggalKoreksi!),
              // Tashilul: selector "Tanggal Hisab" (+ banner merah ijtimak
              // belum terjadi) diletakkan DI ANTARA kartu Awal Bulan dan
              // kartu hasil hisab, tepat di atas kartu yg dikendalikannya.
              sisipanSebelumKartuHisab: [
          if (namaMetode == 'Tashilul Amtsilah')
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              // Label di ATAS (bukan di samping) supaya SegmentedButton dapat
              // lebar penuh; tiap label 1 baris & mengecil sendiri (FittedBox)
              // agar "Otomatis" tidak terpotong bingkai di layar sempit.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Tanggal Hisab', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int?>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
                      ),
                      segments: [
                        for (final (nilai, teks) in const [
                          (null, 'Otomatis'),
                          (27, '27'),
                          (28, '28'),
                          (29, '29'),
                          (30, '30'),
                        ])
                          ButtonSegment<int?>(
                            value: nilai,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(teks, maxLines: 1, softWrap: false),
                            ),
                          ),
                      ],
                      selected: {_tashilulTanggalHisabManual},
                      onSelectionChanged: (baru) => setState(() => _tashilulTanggalHisabManual = baru.first),
                    ),
                  ),
                ],
              ),
            ),
          if (status == _StatusHisab.belumIjtimak)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ijtima belum terjadi pada tanggal hisab ini -- bujur bulan masih di '
                      'belakang bujur matahari. Hasil di bawah ini mengukur BULAN LAMA (sisa '
                      'siklus sebelumnya), BUKAN hilal awal bulan. Coba tanggal hisab yang '
                      'lebih besar (lebih dekat/setelah ijtima).',
                      style: TextStyle(fontSize: 11.5, color: Colors.red.shade800),
                    ),
                  ),
                ],
              ),
            ),
              ]),
          const SizedBox(height: 12),
          _tabelSeksi(
            judul: 'Markaz & Ijtimak',
            ikon: Icons.explore_outlined,
            children: [
              _baris('Markaz / Tempat Rukyah', lokasi.kecamatan),
              _baris('Lintang', _dms(lokasi.lat, 'LU', 'LS')),
              _baris('Bujur', _dms(lokasi.lng, 'BT', 'BB')),
              _baris('Ketinggian', '${lokasi.elevasiM ?? 0} m'),
              const Divider(height: 18),
              _baris('Ijtimak akhir ${_namaBulanHijriah[bulanSebelumnyaH]} $tahunH',
                  '${_namaHariLengkap[ijtimakLokal.weekday]} ${HijriService.hitungPasaran(ijtimakLokal)}'),
              _baris('Tanggal & Jam',
                  '${ijtimakLokal.day} ${_namaBulanMasehi[ijtimakLokal.month]} ${ijtimakLokal.year}, '
                  '${_jamStr(_utcJamKeLokal(ijtimakUtc, lokasi.utcOffset!))} ${lokasi.zonaWaktu ?? ''}'),
              if (namaMetode == 'Tashilul Amtsilah')
                _baris('Sumber ijtimak', 'Rumus kitab Tashil'),
            ],
          ),
          const SizedBox(height: 12),
          _tabelSeksi(
            judul: 'Data Matahari',
            ikon: Icons.wb_sunny_outlined,
            children: [
              _baris('Deklinasi', _dmsSudut(hasil.deklinasiMatahari)),
              _baris('Sudut Waktu', _dmsSudut(hasil.sudutWaktuMatahari)),
              _baris('Bujur Astronomis', _dmsSudut(hasil.bujurMatahari)),
              _baris('Tinggi Saat Terbenam (Standar)', _dmsSudut(hasil.tinggiMatahariSaatTerbenam)),
              _baris('Ghurub (Maghrib)', '${_jamStr(hasil.ghurubMatahariJam)} ${lokasi.zonaWaktu ?? ''}', tebal: true),
              _baris('Azimut Matahari', _dms(hasil.azimutMatahari, 'BU', 'BS')),
            ],
          ),
          const SizedBox(height: 12),
          _tabelHilal(hasil, memenuhi: memenuhiHariHisab, usiaHilalJam: usiaHilal),
          const SizedBox(height: 12),
          _tabelSeksi(
            judul: 'Data Bulan',
            ikon: Icons.nightlight_outlined,
            children: [
              _baris('Deklinasi', _dmsSudut(hasil.deklinasiBulan)),
              _baris('Sudut Waktu', _dmsSudut(hasil.sudutWaktuBulan)),
              _baris('Bujur Astronomis', _dmsSudut(hasil.bujurBulan)),
              _baris('Azimut Bulan', _dms(hasil.azimutBulan, 'BU', 'BS')),
              _baris('Ghurub Hilal', '${_jamStr(hasil.ghurubHilalJam)} ${lokasi.zonaWaktu ?? ''}'),
              _baris('Lama Hilal (Muksu)', _lamaHilalStr(hasil.lamaHilalJam)),
              _baris('Nurul Hilal', '${hasil.nurulHilal.toStringAsFixed(3)} cm'),
              _baris('Jarak dgn Matahari',
                  '${_dmsSudut(hasil.jarakAzimutMatahariBulan.abs())} di ${hasil.jarakAzimutMatahariBulan >= 0 ? 'utara' : 'selatan'}'),
              _baris('Keadaan Hilal', hasil.keadaanHilalArah),
              _baris('Kemiringan Hilal', _dmsSudut(hasil.kemiringanHilal)),
              // Arah rukyah = 270 + azimut bulan (azimut dari titik Barat, + ke
              // Utara), yaitu arah dari titik Utara searah jarum jam. Tanpa
              // keterangan BU/BS agar tidak dobel dengan baris Azimut Bulan
              // (permintaan alfin 8 Des 2026).
              _baris('Arah Rukyatul Hilal', _dmsSudut((270 + hasil.azimutBulan) % 360)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Dihitung oleh Lajnah Falakiyah. Kriteria: ${_kriteria.label}. '
            'Penetapan resmi Ramadhan/Syawal/Dzulhijjah '
            'tetap menunggu sidang isbat.',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600, height: 1.5),
          ),
          const SizedBox(height: 12),
          const WatermarkFooter(),
        ],
          ),
        ),
      ),
    );
  }

  Widget _tabelKesimpulan(
    HasilHisabDetail hasil,
    int bulanH,
    int tahunH,
    DateTime tanggal1, {
    required _StatusHisab status,
    required DateTime hariHisab,
    required int bulanSebelumnyaH,
    required double usiaHilalJam,
    required bool memenuhiAwalBulan,
    ({HasilHisabDetail hasil, DateTime hari, int tanggal})? koreksi,
    List<Widget> sisipanSebelumKartuHisab = const [],
  }) {
    final (Color warna, IconData ikon, String judul) = switch (status) {
      _StatusHisab.terpenuhi => (AppColors.emerald, Icons.check_circle_rounded, 'Kriteria Imkan Rukyat Terpenuhi'),
      _StatusHisab.istikmal => (Colors.deepOrange.shade700, Icons.info_rounded, 'Istikmal (Kriteria Belum Terpenuhi)'),
      _StatusHisab.belumIjtimak => (Colors.blueGrey.shade700, Icons.warning_amber_rounded, 'Ijtimak Belum Terjadi'),
      _StatusHisab.terlambat => (Colors.blueGrey.shade700, Icons.history_rounded, 'Tanggal Hisab Terlalu Lambat'),
    };
    final warnaAwalBulan = memenuhiAwalBulan ? AppColors.emerald : Colors.deepOrange.shade700;
    String tglStr(DateTime t) =>
        '${_namaHariLengkap[t.weekday]}, ${t.day} ${_namaBulanMasehi[t.month]} ${t.year}';
    final tahunHisabH = bulanH == 1 ? tahunH - 1 : tahunH;

    final skema = Theme.of(context).colorScheme;

    // KARTU 1 -- Hasil hisab (status + hari hisab + keadaan hilal).
    final kartuHisab = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [warna, warna.withOpacity(0.75)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: warna.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(judul, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Hisab akhir ${_namaBulanHijriah[bulanSebelumnyaH]} $tahunHisabH H',
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          Text(tglStr(hariHisab),
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          if (status == _StatusHisab.terlambat) ...[
            const SizedBox(height: 4),
            Text(
                'Hilal sudah berumur ${usiaHilalJam.toStringAsFixed(0)} jam saat ghurub -- ini hilal hari kedua. '
                'Awal bulan dihitung dari ghurub pertama setelah ijtimak (lihat kartu di atas).',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ],
          if (status == _StatusHisab.belumIjtimak) ...[
            const SizedBox(height: 4),
            const Text('Ghurub masih sebelum ijtimak -- tanggal hisab terlalu awal, coba tanggal hisab berikutnya.',
                style: TextStyle(color: Colors.white70, fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              _pilKesimpulan('Tinggi Mar\'i', '${hasil.tinggiHilalMari.toStringAsFixed(2)}\u00b0'),
              const SizedBox(width: 8),
              // Elongasi Mar'i, sama dengan kartu Keadaan Hilal di bawah
              // (permintaan alfin 13 Des 2026); hakiki tetap disebut kecil.
              _pilKesimpulan("Elongasi Mar'i", '${hasil.elongasiMari.toStringAsFixed(2)}\u00b0',
                  catatan: 'hakiki ${hasil.elongasi.toStringAsFixed(2)}\u00b0'),
            ],
          ),
        ],
      ),
    );

    // KARTU 2 -- Kesimpulan Awal Bulan (TIDAK ditampilkan kalau ijtimak
    // belum terjadi: istikmal +2 belum berlaku di kasus itu).
    final kartuAwalBulan = status == _StatusHisab.belumIjtimak
        ? null
        : Container(
            decoration: BoxDecoration(
              color: skema.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: warnaAwalBulan.withOpacity(0.6), width: 1.5),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.event_available_rounded, color: warnaAwalBulan, size: 18),
                    const SizedBox(width: 6),
                    Text('Awal ${_namaBulanHijriah[bulanH]} $tahunH H',
                        style: TextStyle(color: skema.onSurface, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(tglStr(tanggal1),
                    style: TextStyle(color: skema.onSurface, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  koreksi != null
                      ? 'Dari ghurub pertama setelah ijtimak: ${koreksi.tanggal} '
                          '${_namaBulanHijriah[bulanSebelumnyaH]} (${tglStr(koreksi.hari)}), '
                          'tinggi mar\'i ${koreksi.hasil.tinggiHilalMari.toStringAsFixed(2)}\u00b0, '
                          'elongasi ${koreksi.hasil.elongasi.toStringAsFixed(2)}\u00b0 \u2192 '
                          '${memenuhiAwalBulan ? 'memenuhi kriteria, esok harinya' : 'istikmal, lusa'}.'
                      : memenuhiAwalBulan
                          ? 'Hilal memenuhi kriteria pada ghurub hari hisab \u2192 esok harinya.'
                          : 'Istikmal: hilal belum memenuhi kriteria pada ghurub hari hisab \u2192 lusa.',
                  style: TextStyle(color: skema.onSurfaceVariant, fontSize: 11.5),
                ),
              ],
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kartuAwalBulan != null) ...[kartuAwalBulan, const SizedBox(height: 12)],
        ...sisipanSebelumKartuHisab,
        kartuHisab,
      ],
    );
  }

  Widget _pilKesimpulan(String label, String nilai, {String? catatan}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
            Text(nilai, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
            if (catatan != null) Text(catatan, style: const TextStyle(color: Colors.white60, fontSize: 9.5)),
          ],
        ),
      ),
    );
  }

  Widget _tabelHilal(HasilHisabDetail hasil, {required bool memenuhi, required double usiaHilalJam}) {
    final warna = memenuhi ? AppColors.emerald : Colors.deepOrange.shade700;
    return Container(
      decoration: BoxDecoration(
        color: warna.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: warna.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nightlight_round, color: warna, size: 18),
              const SizedBox(width: 6),
              Text('Keadaan Hilal', style: TextStyle(color: warna, fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          // Koreksi pengguna: elongasi dipecah Hakiki / Mar'i, sejajar
          // dgn tinggi hilal Hakiki / Mar'i.
          Row(
            children: [
              Expanded(child: _statHilal('Tinggi Hakiki', hasil.tinggiHilalHakiki, warna)),
              const SizedBox(width: 10),
              Expanded(child: _statHilal("Tinggi Mar'i", hasil.tinggiHilalMari, warna)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _statHilal('Elongasi Hakiki', hasil.elongasi, warna)),
              const SizedBox(width: 10),
              Expanded(child: _statHilal("Elongasi Mar'i", hasil.elongasiMari, warna)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Usia hilal saat ghurub: ${usiaHilalJam < 0 ? '-' : ''}${_jamStr(usiaHilalJam.abs())} '
            '\u2022 Kriteria: ${_kriteria.label}',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _statHilal(String label, double nilai, Color warna) {
    return Column(
      children: [
        Text('${nilai.toStringAsFixed(2)}\u00b0', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: warna)),
        Text(label, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _tabelSeksi({required String judul, required IconData ikon, required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withOpacity(0.15)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 17, color: AppColors.emerald),
              const SizedBox(width: 6),
              Text(judul, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _baris(String label, String nilai, {bool tebal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600))),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(nilai, textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, fontWeight: tebal ? FontWeight.bold : FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  /// Khusus Tashilul Amtsilah: TRUE kalau bujur bulan MASIH DI BELAKANG
  /// bujur matahari pd tanggalHisab yg diuji -- artinya ijtima BELUM
  /// terjadi (sedang menguji sisa bulan tua dari siklus sebelumnya, BUKAN
  /// hilal awal bulan baru). Dipakai utk peringatan di UI (lihat laporan
  /// pengguna: tanggalHisab 27/28 di suatu bulan memberi Elongasi yg
  /// turun-naik janggal, krn ijtima baru terjadi di antara tanggalHisab
  /// 28 & 29 bulan itu).
  bool _tashilulSebelumIjtima(HasilHisabDetail hasil) {
    final selisih = ((hasil.bujurBulan - hasil.bujurMatahari + 180) % 360) - 180;
    return selisih < 0;
  }

  String _dmsSudut(double derajat) {
    final neg = derajat < 0;
    // Dibulatkan dulu ke 0,01 detik lalu dipecah, supaya tidak muncul
    // 60.00" (sisa pembulatan harus dibawa ke menit/derajat).
    final total = (derajat.abs() * 360000).round();
    final d = total ~/ 360000;
    final m = (total % 360000) ~/ 6000;
    final s = (total % 6000) / 100;
    return '${neg ? '-' : ''}$d\u00b0 $m\' ${s.toStringAsFixed(2)}"';
  }

  String _dms(double derajat, String labelPositif, String labelNegatif) {
    final label = derajat >= 0 ? labelPositif : labelNegatif;
    return '${_dmsSudut(derajat.abs())} $label';
  }

  double _utcJamKeLokal(DateTime utc, int utcOffset) {
    final lokal = utc.add(Duration(hours: utcOffset));
    return lokal.hour + lokal.minute / 60 + (lokal.second + lokal.millisecond / 1000) / 3600;
  }

  String _jamStr(double jamDesimal) {
    // Bulatkan ke detik dulu baru dipecah: dulu 03:23:59,97 tampil
    // "03:23:60" (laporan alfin 13 Des 2026).
    final total = (jamDesimal * 3600).round();
    final j = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    return '${j.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _lamaHilalStr(double jamDesimal) {
    final total = (jamDesimal * 3600).round();
    final j = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    return '${j}j ${m}m ${s}d';
  }
}

/// Status kartu kesimpulan hisab awal bulan.
/// - terpenuhi    : sudah ijtimak & memenuhi kriteria terpilih -> awal bulan = hari hisab + 1
/// - istikmal     : sudah ijtimak tapi belum memenuhi -> awal bulan = hari hisab + 2
/// - belumIjtimak : (khusus Tashilul) ghurub hari hisab masih sebelum ijtimak ->
///                  tidak ada tanggal awal bulan, tanggal hisab terlalu awal
///  - terlambat    : (khusus Tashilul) usia hilal di hari hisab >= 24 jam ->
///                  awal bulan dihitung ulang dari ghurub pertama setelah ijtimak
enum _StatusHisab { terpenuhi, istikmal, belumIjtimak, terlambat }
