import 'dart:async';
import '../services/libur_nasional.dart';
import 'package:flutter/material.dart';
import '../widgets/lompat_tanggal_sheet.dart';
import '../services/lokasi_pilihan_service.dart';
import '../services/lokasi_cache_service.dart';
import '../services/kegiatan_service.dart';
import '../widgets/kegiatan_widgets.dart';
import 'kegiatan_screen.dart';
import '../models/kecamatan_model.dart';
import '../services/hijri_service.dart';
import '../services/as_syahru_service.dart';
import '../services/meeus_hisab_service.dart';
import '../services/meeus_presisi_tinggi_service.dart';
import '../services/tashilul_amtsilah_adapter.dart';
import '../theme/app_theme.dart';
import '../widgets/watermark_footer.dart';
import '../widgets/home_button.dart';
import '../widgets/kalender_cetak.dart';
import 'kriteria_hilal_settings_sheet.dart';
import 'pengingat_ibadah_screen.dart';
import '../services/pengingat_ibadah_service.dart';
import '../widgets/location_picker_sheet.dart';

/// Kalender dua sistem (Hijriah & Masehi) -- navigasi per bulan Masehi,
/// tiap hari otomatis menampilkan tanggal Hijriah yang sepadan (dihitung
/// dari HijriService, mesin hisab live yang sama dipakai di seluruh
/// aplikasi).
///
/// CATATAN JUJUR: hari-hari penting yang ditandai di sini (Maulid, Isra
/// Mi'raj, dst.) TETAP tanggalnya secara hisab urutan hari dalam bulan
/// Hijriah -- BEDA dari awal Ramadhan/Syawal/Dzulhijjah yang butuh
/// penetapan resmi (sidang isbat/rukyat). Semua tanggal Hijriah di
/// kalender ini tetap PERKIRAAN hisab (bisa berbeda 1 hari dari
/// penetapan resmi), sama seperti fitur Hijriah lain di aplikasi ini.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key, this.lokasiAwal});

  /// Lokasi awal (opsional). Kalau null, ikut lokasi kalender Beranda.
  final KecamatanModel? lokasiAwal;

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  KecamatanModel? _lokasi;
  bool _memuatLokasi = false;
  bool _tashilulSiap = false;
  Set<String> _tanggalKegiatan = {};
  DateTime _bulanTampil = DateTime(DateTime.now().year, DateTime.now().month, 1);

  static const _namaBulanMasehi = {
    1: 'Januari', 2: 'Februari', 3: 'Maret', 4: 'April', 5: 'Mei', 6: 'Juni',
    7: 'Juli', 8: 'Agustus', 9: 'September', 10: 'Oktober', 11: 'November', 12: 'Desember',
  };
  static const _namaHariLengkap = {1: 'Senin', 2: 'Selasa', 3: 'Rabu', 4: 'Kamis', 5: 'Jumat', 6: 'Sabtu', 7: 'Ahad'};
  /// Hari-hari penting yang tanggal hisabnya TETAP (urutan hari dalam
  /// bulan Hijriah), BUKAN yang butuh penetapan resmi.
  static const _hariPenting = {
    (1, 1): 'Tahun Baru Islam',
    (1, 10): 'Hari Asyura',
    (3, 12): 'Maulid Nabi Muhammad SAW',
    (7, 27): "Isra Mi'raj",
    (9, 17): 'Nuzulul Quran',
    (12, 9): 'Hari Arafah',
  };

  @override
  void initState() {
    super.initState();
    _muatTashilul();
    _muatTandaKegiatan();
    if (widget.lokasiAwal != null) {
      _lokasi = _denganZona(widget.lokasiAwal!);
    } else {
      _muatLokasiAwal();
    }
  }

  Future<void> _muatTandaKegiatan() async {
    final t = await KegiatanService.instance.tanggalBerkegiatan();
    if (mounted) setState(() => _tanggalKegiatan = t);
  }

  /// Data tabel Tashilul Amtsilah dimuat di latar; kalau gagal, kartu
  /// Tashil saja yang tidak muncul di detail hari.
  Future<void> _muatTashilul() async {
    try {
      await TashilulAmtsilahAdapter.muatData();
      if (mounted) setState(() => _tashilulSiap = TashilulAmtsilahAdapter.sudahSiap);
    } catch (_) {}
  }

  /// Lokasi pilihan terakhir (tersimpan) dipakai lagi; kalau tidak ada,
  /// ikut lokasi kalender Beranda.
  Future<void> _muatLokasiAwal() async {
    final tersimpan = await LokasiPilihanService.instance.ambil(LokasiPilihanService.menuKalender);
    if (tersimpan != null) {
      if (mounted) setState(() => _lokasi = _denganZona(tersimpan));
      return;
    }
    await _muatLokasiDariGps();
  }

  /// Memakai [LokasiCacheService], sumber yang sama dengan kalender Beranda.
  /// Dulu layar ini memanggil GPS sendiri tanpa cadangan, sehingga saat GPS
  /// lambat/gagal tanggal Hijriah kosong padahal di Beranda tampil (laporan
  /// pengguna 23 Des 2026). Lokasi terakhir ditampilkan dulu, lalu diganti
  /// posisi terkini bila GPS berhasil.
  Future<void> _muatLokasiDariGps({bool paksaRefresh = false}) async {
    setState(() => _memuatLokasi = true);
    try {
      final seketika = await LokasiCacheService.instance.lokasiSeketika();
      if (mounted && seketika != null) setState(() => _lokasi = _denganZona(seketika));
      final terkini = await LokasiCacheService.instance.ambilLokasi(paksaRefresh: paksaRefresh);
      if (mounted && terkini != null) setState(() => _lokasi = _denganZona(terkini));
    } catch (_) {
      // Diamkan -- kalender tetap tampil dengan lokasi terakhir (bila ada).
    } finally {
      if (mounted) setState(() => _memuatLokasi = false);
    }
  }

  /// Lokasi tanpa data zona waktu memakai zona waktu HP; tanpa ini tanggal
  /// Hijriah tidak bisa dihitung dan kolomnya kosong.
  static KecamatanModel _denganZona(KecamatanModel k) => k.utcOffset != null
      ? k
      : KecamatanModel(
          id: k.id, kecamatan: k.kecamatan, kabupaten: k.kabupaten, provinsi: k.provinsi,
          lat: k.lat, lng: k.lng, latDms: k.latDms, lngDms: k.lngDms,
          elevasiM: k.elevasiM, zonaWaktu: k.zonaWaktu, kelurahan: k.kelurahan,
          utcOffset: DateTime.now().timeZoneOffset.inHours,
        );

  Future<void> _gantiLokasi() async {
    final terpilih = await LocationPickerSheet.show(context, judul: 'Pilih Lokasi untuk Kalender');
    if (terpilih == kPilihGpsSentinel) {
      await LokasiPilihanService.instance.hapus(LokasiPilihanService.menuKalender);
      await _muatLokasiDariGps(paksaRefresh: true);
    } else if (terpilih is KecamatanModel) {
      await LokasiPilihanService.instance.simpan(LokasiPilihanService.menuKalender, terpilih);
      if (mounted) setState(() => _lokasi = _denganZona(terpilih));
    }
  }

  /// Acuan lompatan: tanggal terakhir yang dibuka, atau hari ini bila
  /// bulan yang tampil adalah bulan ini.
  DateTime _acuanLompat = DateTime.now();

  Future<void> _lompat() async {
    final l = _lokasi;
    final t = await tampilkanLompatTanggal(
      context,
      acuan: _acuanLompat,
      lat: l?.lat ?? -7.8167,
      lng: l?.lng ?? 112.0,
      utcOffset: l?.utcOffset ?? 7,
      elevasiM: (l?.elevasiM ?? 0).toDouble(),
    );
    if (t == null || !mounted) return;
    final tgl = DateTime(t.year, t.month, t.day);
    setState(() {
      _bulanTampil = DateTime(tgl.year, tgl.month, 1);
      _acuanLompat = tgl;
    });
    // Langsung buka detail tanggal tujuan.
    TanggalHijriah? hijri;
    String? namaPenting;
    if (l != null && l.utcOffset != null) {
      hijri = HijriService.instance.konversi(tgl, lat: l.lat, lng: l.lng, utcOffset: l.utcOffset!, elevasiM: (l.elevasiM ?? 0).toDouble());
      namaPenting = _hariPenting[(hijri.bulanH, hijri.hari)];
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tampilkanDetailHari(tgl, hijri, namaPenting);
    });
  }

  void _gantiBulan(int delta) {
    setState(() {
      _bulanTampil = DateTime(_bulanTampil.year, _bulanTampil.month + delta, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Gaya kalender cetak dipakai di mode terang DAN gelap (permintaan
    // alfin 7 Des 2026).
    final gelap = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: gelap ? null : const Color(0xFFF7F5F1),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: const Text('Kalender Hijriah & Masehi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.event_note_rounded),
            tooltip: 'Catatan Kegiatan',
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KegiatanScreen()));
              _muatTandaKegiatan();
            },
          ),
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined),
            tooltip: 'Pengingat Puasa & Hari Besar',
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const PengingatIbadahScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Kriteria Imkan Rukyat',
            onPressed: () async {
              final berubah = await KriteriaHilalSettingsSheet.show(context);
              if (berubah == true && context.mounted) setState(() {});
              // Tanggal Hijriah bisa bergeser: pengingat ikut dijadwal ulang.
              if (berubah == true) unawaited(PengingatIbadahService.instance.jadwalkanUlang().catchError((_) {}));
            },
          ),
          HomeButton(),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildBarisLokasi(),
            _buildHeaderCetak(),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  // Batasi lebar maksimum -- tanpa ini, di layar lebar
                  // (desktop/tablet/web) 7 kolom jadi sangat lebar, dan
                  // karena tingginya proporsional (childAspectRatio),
                  // kotak kalender jadi raksasa. Dibatasi supaya ukurannya
                  // tetap wajar seperti di HP, cukup diberi ruang kosong
                  // di kiri-kanan pada layar lebar.
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _buildKalenderCetak(),
                ),
              ),
            ),
            _buildCatatan(),
            const WatermarkFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildBarisLokasi() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Row(
        children: [
          Icon(Icons.location_on_outlined, size: 15, color: Colors.grey.shade500),
          const SizedBox(width: 6),
          Expanded(
            child: _memuatLokasi
                ? Text('Mengambil lokasi...', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500))
                : Text(
                    _lokasi != null
                        ? [_lokasi!.kelurahan, _lokasi!.kecamatan].where((e) => e != null).join(', ')
                        : 'Lokasi belum tersedia',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                  ),
          ),
          TextButton(
            onPressed: _memuatLokasi ? null : _gantiLokasi,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero),
            child: const Text('Ganti Lokasi', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // ===================== Gaya "kalender cetak" (mode terang) =====================
  //
  // Permintaan alfin (7 Des 2026): di mode terang kalender dibuat seperti
  // kalender dinding cetak -- latar putih, baris = hari (label berwarna,
  // Ahad merah, Jumat hijau), kolom = pekan, angka Masehi besar, tanggal
  // Hijriah kecil (angka Arab) di pojok kanan atas, pasaran di bawah.
  // Mode gelap tetap memakai grid lama.

  /// Bulan Hijriah awal & akhir yang tercakup bulan Masehi yang tampil.
  (TanggalHijriah, TanggalHijriah)? _rentangHijriah() {
    final lokasi = _lokasi;
    if (lokasi == null || lokasi.utcOffset == null) return null;
    final hariTerakhir = DateTime(_bulanTampil.year, _bulanTampil.month + 1, 0);
    TanggalHijriah k(DateTime t) => HijriService.instance.konversi(t, lat: lokasi.lat, lng: lokasi.lng, utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble());
    return (k(_bulanTampil), k(hariTerakhir));
  }

  Widget _buildHeaderCetak() {
    final rentang = _rentangHijriah();
    final gelap = Theme.of(context).brightness == Brightness.dark;
    Widget pilHijriah() {
      if (rentang == null) return const SizedBox.shrink();
      final (awal, akhir) = rentang;
      final sama = awal.bulanH == akhir.bulanH && awal.tahunH == akhir.tahunH;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: gelap ? const Color(0xFF34302E) : const Color(0xFF2B2B2B), borderRadius: BorderRadius.circular(20)),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '${awal.namaBulanH} ${awal.tahunH}', style: const TextStyle(color: Colors.white)),
            if (!sama) ...[
              const TextSpan(text: '  |  ', style: TextStyle(color: Colors.white54)),
              TextSpan(text: '${akhir.namaBulanH} ${akhir.tahunH}', style: const TextStyle(color: AppColors.goldLight)),
            ],
          ]),
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _gantiBulan(-1)),
          Container(
            width: 42, height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: gelap ? const Color(0xFF5A3A36) : const Color(0xFF4A2C2C), borderRadius: BorderRadius.circular(10)),
            child: Text(_bulanTampil.month.toString().padLeft(2, '0'),
                style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
            onTap: _lompat,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pilHijriah(),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${_namaBulanMasehi[_bulanTampil.month]} ', style: TextStyle(color: gelap ? AppColors.primaryDark : AppColors.emerald, fontSize: 24, fontWeight: FontWeight.w800)),
                    TextSpan(text: '${_bulanTampil.year}', style: TextStyle(color: gelap ? AppColors.textDark : KalenderCetak.gelapHari, fontSize: 16, fontWeight: FontWeight.w600)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.manage_search_rounded),
            tooltip: 'Lompat ke tanggal',
            onPressed: _lompat,
          ),
          IconButton(icon: const Icon(Icons.chevron_right_rounded), onPressed: () => _gantiBulan(1)),
        ],
      ),
    );
  }

  Widget _buildKalenderCetak() {
    final lokasi = _lokasi;
    final hari1 = DateTime(_bulanTampil.year, _bulanTampil.month, 1);
    final jumlahHari = DateTime(_bulanTampil.year, _bulanTampil.month + 1, 0).day;
    final offsetAwal = hari1.weekday % 7; // Ahad = 0
    final jumlahPekan = ((offsetAwal + jumlahHari) / 7).ceil();
    final now = DateTime.now();

    Widget sel(int pekan, int kolom) {
      final tanggal = hari1.add(Duration(days: pekan * 7 + kolom - offsetAwal));
      final diLuar = tanggal.month != _bulanTampil.month || tanggal.year != _bulanTampil.year;
      final hariIni = tanggal.year == now.year && tanggal.month == now.month && tanggal.day == now.day;
      TanggalHijriah? hijri;
      String? namaPenting;
      if (!diLuar && lokasi != null && lokasi.utcOffset != null) {
        hijri = HijriService.instance.konversi(tanggal, lat: lokasi.lat, lng: lokasi.lng, utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble());
        namaPenting = _hariPenting[(hijri.bulanH, hijri.hari)];
      }
      return SelKalenderCetak(
        kolom: kolom,
        tanggal: tanggal.day,
        pasaran: HijriService.hitungPasaran(tanggal),
        hariHijriah: hijri?.hari,
        hariIni: hariIni,
        diLuarBulan: diLuar,
        hariPenting: namaPenting != null,
        adaKegiatan: _tanggalKegiatan.contains(KegiatanService.kunci(tanggal)),
        libur: LiburNasional.pada(tanggal)?.jenis,
        onTap: diLuar ? null : () => _tampilkanDetailHari(tanggal, hijri, namaPenting),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3A3634) : const Color(0xFFE6E2DC)),
        ),
        child: Column(
          children: [
            const KepalaHariCetak(),
            const SizedBox(height: 4),
            for (var pekan = 0; pekan < jumlahPekan; pekan++)
              SizedBox(
                height: 64,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (var k = 0; k < 7; k++) Expanded(child: sel(pekan, k))],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kolomMetodeDialog(
    String namaMetode,
    ({bool memenuhi, double tinggiHilal, double elongasi, double usiaHilalJam}) hilal,
    DateTime ijtimakWib,
  ) {
    final warna = hilal.memenuhi ? AppColors.emerald : Colors.deepOrange.shade700;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: warna.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: warna.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(namaMetode, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            'Ijtimak: ${ijtimakWib.day}/${ijtimakWib.month}/${ijtimakWib.year} '
            '${ijtimakWib.hour.toString().padLeft(2, '0')}:${ijtimakWib.minute.toString().padLeft(2, '0')}',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 3),
          Text('Tinggi: ${hilal.tinggiHilal.toStringAsFixed(2)}\u00b0', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
          Text('Elongasi: ${hilal.elongasi.toStringAsFixed(2)}\u00b0', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(hilal.memenuhi ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 13, color: warna),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  hilal.memenuhi ? 'Terpenuhi' : 'Istikmal',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: warna),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }



  void _tampilkanDetailHari(DateTime tanggalMasehi, TanggalHijriah? hijri, String? namaPenting) {
    _acuanLompat = tanggalMasehi;
    // Hitung KETIGA metode untuk perbandingan, terlepas dari metode mana
    // yang sedang "aktif" secara global. Ketiganya pakai ijtimak hasil
    // perhitungannya SENDIRI (bisa beda beberapa menit satu sama lain,
    // ini memang sengaja).
    ({bool memenuhi, double tinggiHilal, double elongasi, double usiaHilalJam})? hilalMeeus;
    ({bool memenuhi, double tinggiHilal, double elongasi, double usiaHilalJam})? hilalAsSyahru;
    ({bool memenuhi, double tinggiHilal, double elongasi, double usiaHilalJam})? hilalPresisiTinggi;
    DateTime? ijtimakMeeusUtc;
    DateTime? ijtimakAsSyahruUtc;
    DateTime? ijtimakPresisiTinggiUtc;
    ({bool memenuhi, double tinggiHilal, double elongasi, double usiaHilalJam})? hilalTashilul;
    DateTime? ijtimakTashilulUtc;
    final lokasi = _lokasi;
    if (hijri != null && lokasi != null && lokasi.utcOffset != null) {
      ijtimakMeeusUtc = MeeusHisabService.cariIjtimakUtc(tahunH: hijri.tahunH, bulanH: hijri.bulanH);
      ijtimakAsSyahruUtc = AsSyahruService.cariIjtimakUtc(tahunH: hijri.tahunH, bulanH: hijri.bulanH);
      ijtimakPresisiTinggiUtc = MeeusPresisiTinggiService.cariIjtimakUtc(tahunH: hijri.tahunH, bulanH: hijri.bulanH);

      hilalMeeus = HijriService.hitungKeadaanHilalPadaIjtimak(
        ijtimakWib: ijtimakMeeusUtc.add(const Duration(hours: 7)),
        lat: lokasi.lat,
        lng: lokasi.lng,
        utcOffset: lokasi.utcOffset!,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        paksaMetode: MetodeHisab.jeanMeeus,
      );
      hilalAsSyahru = HijriService.hitungKeadaanHilalPadaIjtimak(
        ijtimakWib: ijtimakAsSyahruUtc.add(const Duration(hours: 7)),
        lat: lokasi.lat,
        lng: lokasi.lng,
        utcOffset: lokasi.utcOffset!,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        paksaMetode: MetodeHisab.asySyahru,
      );
      final hasilPresisiTinggi = MeeusPresisiTinggiService.hitung(
        ijtimakUtc: ijtimakPresisiTinggiUtc,
        lat: lokasi.lat,
        lng: lokasi.lng,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        utcOffset: lokasi.utcOffset!,
      );
      // Kriteria mengikuti pengaturan aplikasi (HijriService.kriteriaAktif).
      final usiaPresisiTinggi = hasilPresisiTinggi.usiaHilalJam(
          ijtimakUtc: ijtimakPresisiTinggiUtc, utcOffset: lokasi.utcOffset!);
      hilalPresisiTinggi = (
        memenuhi: hasilPresisiTinggi.memenuhiKriteria(HijriService.kriteriaAktif, usiaHilalJam: usiaPresisiTinggi),
        tinggiHilal: hasilPresisiTinggi.tinggiHilalMari,
        elongasi: hasilPresisiTinggi.elongasi,
        usiaHilalJam: usiaPresisiTinggi,
      );

      // Tashilul Amtsilah -- sama dengan kolom Tashil di Tabel Ijtimak.
      if (_tashilulSiap) {
        try {
          final elev = (lokasi.elevasiM ?? 0).toDouble();
          final ijtimakT = TashilulAmtsilahAdapter.cariIjtimakUtc(
            tahunH: hijri.tahunH, bulanH: hijri.bulanH,
            lat: lokasi.lat, lng: lokasi.lng, elevasiM: elev, utcOffset: lokasi.utcOffset!,
          );
          final hasilT = TashilulAmtsilahAdapter.hitung(
            ijtimakUtc: ijtimakT, lat: lokasi.lat, lng: lokasi.lng, elevasiM: elev, utcOffset: lokasi.utcOffset!,
          );
          final usiaT = TashilulAmtsilahAdapter.usiaHilalJam(
            hasil: hasilT, ijtimakUtc: ijtimakT, lat: lokasi.lat, lng: lokasi.lng, elevasiM: elev, utcOffset: lokasi.utcOffset!,
          );
          ijtimakTashilulUtc = ijtimakT;
          hilalTashilul = (
            memenuhi: hasilT.memenuhiKriteria(HijriService.kriteriaAktif, usiaHilalJam: usiaT),
            tinggiHilal: hasilT.tinggiHilalMari,
            elongasi: hasilT.elongasi,
            usiaHilalJam: usiaT,
          );
        } catch (_) {
          // Kartu Tashil tidak muncul kalau perhitungan gagal.
        }
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_namaHariLengkap[tanggalMasehi.weekday]} ${HijriService.hitungPasaran(tanggalMasehi)}, '
              '${tanggalMasehi.day} ${_namaBulanMasehi[tanggalMasehi.month]} ${tanggalMasehi.year}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            if (hijri != null)
              Text(hijri.label, style: AppTypography.bodyLg(color: AppColors.emerald))
            else
              Text('Tanggal Hijriah tidak tersedia (lokasi belum dipilih)', style: TextStyle(color: Colors.grey.shade500)),
            if (LiburNasional.pada(tanggalMasehi) case final libur?) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: KalenderCetak.merahAhad.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(libur.cutiBersama ? Icons.beach_access_rounded : Icons.event_busy_rounded, size: 16, color: KalenderCetak.merahAhad),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        libur.cutiBersama ? libur.label : 'Libur Nasional: ${libur.label}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (namaPenting != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.gold.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, size: 16, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Text(namaPenting, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
            const Divider(height: 24),
            DaftarKegiatanHari(tanggal: tanggalMasehi, onBerubah: _muatTandaKegiatan),
            if (hijri != null && hilalMeeus != null && hilalAsSyahru != null && hilalPresisiTinggi != null) ...[
              const Divider(height: 24),
              Text('Keadaan Hilal Awal ${hijri.namaBulanH} -- Perbandingan Metode',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey.shade700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(width: 160, child: _kolomMetodeDialog('Jean Meeus', hilalMeeus, ijtimakMeeusUtc!.add(const Duration(hours: 7)))),
                  SizedBox(width: 160, child: _kolomMetodeDialog('As-Syahru', hilalAsSyahru, ijtimakAsSyahruUtc!.add(const Duration(hours: 7)))),
                  SizedBox(width: 160, child: _kolomMetodeDialog('Meeus Presisi Tinggi', hilalPresisiTinggi, ijtimakPresisiTinggiUtc!.add(const Duration(hours: 7)))),
                  if (hilalTashilul != null && ijtimakTashilulUtc != null)
                    SizedBox(width: 160, child: _kolomMetodeDialog('Tashilul Amtsilah', hilalTashilul, ijtimakTashilulUtc.add(const Duration(hours: 7)))),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Waktu ijtimak bisa berbeda beberapa menit antar metode -- '
                'lihat masing-masing tabel di atas.',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 8),
              Text(
                'Metode aktif saat ini (dipakai untuk menentukan tanggal Hijriah di atas): ${HijriService.metodeAktif.label}.',
                style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500, fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Tanggal Hijriah perkiraan hisab, bisa berbeda 1 hari dari penetapan resmi.',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  /// Daftar libur nasional & cuti bersama di bulan yang tampil.
  List<Widget> _daftarLiburBulanIni() {
    final daftar = LiburNasional.dalamBulan(_bulanTampil.year, _bulanTampil.month);
    if (daftar.isEmpty) {
      if (LiburNasional.tahunTersedia.contains(_bulanTampil.year)) return const [];
      return [
        const SizedBox(height: 6),
        Text('Data libur nasional ${_bulanTampil.year} belum tersedia (menunggu SKB 3 Menteri).',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500)),
      ];
    }
    final merah = KalenderCetak.warnaKolom(0, gelap: Theme.of(context).brightness == Brightness.dark);
    return [
      const SizedBox(height: 6),
      for (final (t, l) in daftar)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '${t.day} ${_namaBulanMasehi[t.month]}  ', style: TextStyle(fontWeight: FontWeight.w700, color: l.cutiBersama ? Colors.grey.shade600 : merah)),
              TextSpan(text: l.label, style: TextStyle(color: Colors.grey.shade600)),
            ]),
            style: const TextStyle(fontSize: 11),
          ),
        ),
    ];
  }

  Widget _buildCatatan() {
    final terang = Theme.of(context).brightness == Brightness.light;
    Widget legenda(Color warna, String label) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              legenda(AppColors.gold, 'Hari ini'),
              legenda(KalenderCetak.warnaKolom(0, gelap: !terang), 'Ahad'),
              legenda(KalenderCetak.warnaKolom(5, gelap: !terang), 'Jumat'),
              legenda(AppColors.gold, 'Hari penting'),
              legenda(KalenderCetak.warnaKolom(0, gelap: !terang), 'Libur nasional'),
              legenda(KalenderCetak.latarLibur(gelap: !terang).withAlpha(0x66), 'Cuti bersama'),
            ],
          ),
          ..._daftarLiburBulanIni(),
          const SizedBox(height: 6),
          Text(
            'Angka kecil di atas: tanggal Hijriah (angka Arab). '
            'Awal Ramadhan/Syawal/Dzulhijjah TIDAK ditandai di sini karena butuh penetapan resmi. '
            'Semua tanggal Hijriah adalah perkiraan hisab, bisa berbeda 1 hari dari sidang isbat/rukyat.',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500, height: 1.4),
          ),
        ],
      ),
    );
  }
}
