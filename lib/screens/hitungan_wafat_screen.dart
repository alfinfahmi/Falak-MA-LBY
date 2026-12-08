import 'package:flutter/material.dart';
import '../services/catatan_wafat_service.dart';
import '../services/kegiatan_service.dart';
import '../models/kecamatan_model.dart';
import '../services/hijri_service.dart';
import '../services/hitungan_wafat_service.dart';
import '../services/lokasi_cache_service.dart';
import '../theme/app_theme.dart';
import '../widgets/watermark_footer.dart';
import '../widgets/cadangan_data.dart';

/// Menu "Hitungan Wafat": tanggal selamatan 3, 7, 40, 100 hari, pendak
/// pisan, pendak pindo dan nyewu dari tanggal wafat (alfin 8 Des 2026).
class HitunganWafatScreen extends StatefulWidget {
  const HitunganWafatScreen({super.key});

  @override
  State<HitunganWafatScreen> createState() => _HitunganWafatScreenState();
}

class _HitunganWafatScreenState extends State<HitunganWafatScreen> {
  DateTime _wafat = DateTime.now();
  bool _setelahMaghrib = false;
  KecamatanModel? _lokasi;
  final _namaCtrl = TextEditingController();
  String? _idAktif; // catatan yang sedang dibuka (null = baru)
  List<CatatanWafat> _catatan = [];

  static const _namaBulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  @override
  void initState() {
    super.initState();
    LokasiCacheService.instance.ambilLokasi().then((l) {
      if (mounted && l != null && l.utcOffset != null) setState(() => _lokasi = l);
    }).catchError((_) {});
    _muatCatatan();
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatCatatan() async {
    final c = await CatatanWafatService.instance.semua();
    if (mounted) setState(() => _catatan = c);
  }

  void _pesan(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _simpan() async {
    final nama = _namaCtrl.text.trim();
    if (nama.isEmpty) {
      _pesan('Isi dulu nama almarhum/almarhumah');
      return;
    }
    final id = _idAktif ?? DateTime.now().microsecondsSinceEpoch.toString();
    await CatatanWafatService.instance.simpan(CatatanWafat(
      id: id,
      nama: nama,
      tanggalWafat: _wafat,
      setelahMaghrib: _setelahMaghrib,
    ));
    _idAktif = id;
    await _muatCatatan();
    _pesan('Catatan "$nama" disimpan');
  }

  void _buka(CatatanWafat c) {
    setState(() {
      _idAktif = c.id;
      _namaCtrl.text = c.nama;
      _wafat = c.tanggalWafat;
      _setelahMaghrib = c.setelahMaghrib;
    });
  }

  void _baru() {
    setState(() {
      _idAktif = null;
      _namaCtrl.clear();
      _wafat = DateTime.now();
      _setelahMaghrib = false;
    });
  }

  Future<void> _hapus(CatatanWafat c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text('Catatan "${c.nama}" beserta alarm pengingatnya akan dihapus dari HP ini.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await CatatanWafatService.instance.hapus(c.id);
    await KegiatanService.instance.hapusSumber('wafat:${c.id}');
    if (_idAktif == c.id) _baru();
    await _muatCatatan();
  }

  Future<void> _cadangkan() async {
    await bagikanCadangan(context);
  }

  Future<void> _pulihkan() async {
    final ok = await pulihkanCadangan(context);
    if (ok) await _muatCatatan();
  }

  /// Buat catatan kegiatan + alarm untuk setiap acara yang belum lewat
  /// (pagi hari sebelum malam peringatan, jam 07:00). Pengingat lama dari
  /// almarhum yang sama diganti.
  Future<void> _pasangPengingat() async {
    final id = _idAktif;
    final nama = _namaCtrl.text.trim();
    if (id == null || nama.isEmpty) return;
    await KegiatanService.instance.mintaIzin();
    final sumber = 'wafat:$id';
    await KegiatanService.instance.hapusSumber(sumber);
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    var n = 0;
    for (final h in HitunganWafatService.hitung(_wafat, setelahMaghrib: _setelahMaghrib)) {
      final malam = DateTime(h.tanggal.year, h.tanggal.month, h.tanggal.day - 1);
      if (malam.isBefore(hariIni)) continue;
      await KegiatanService.instance.simpan(Kegiatan(
        id: '$sumber:${h.acara.selisihHari}',
        tanggal: malam,
        judul: '${h.acara.nama} ($nama)',
        catatan: 'Peringatan ${h.acara.keterangan} wafatnya $nama: malam ${h.hari} ${h.pasaran} '
            '(${HitunganWafatService.hariDari(malam)} sore), ${_masehi(h.tanggal)}.',
        menitPengingat: 7 * 60,
        sumber: sumber,
      ));
      n++;
    }
    _pesan(n == 0
        ? 'Semua acara sudah lewat, tidak ada pengingat yang dipasang'
        : '$n pengingat dipasang (jam 07:00 di hari malam peringatan). Lihat di Kalender > Catatan Kegiatan.');
  }

  /// Acara terdekat yang belum lewat, untuk ringkasan di daftar catatan.
  String _acaraBerikutnya(CatatanWafat c) {
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    for (final h in HitunganWafatService.hitung(c.tanggalWafat, setelahMaghrib: c.setelahMaghrib)) {
      if (!h.tanggal.isBefore(hariIni)) {
        return '${h.acara.keterangan}: ${h.hari} ${h.pasaran}, ${_masehi(h.tanggal)} (${_jarak(h.tanggal)})';
      }
    }
    return 'Semua hitungan (sampai nyewu) sudah lewat';
  }

  String _masehi(DateTime t) => '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

  /// Tanggal Hijriah memakai lokasi pengguna; cadangan Lirboyo, Kediri.
  String _hijri(DateTime t) {
    try {
      final l = _lokasi;
      final h = HijriService.instance.konversi(
        t,
        lat: l?.lat ?? -7.8167,
        lng: l?.lng ?? 112.0000,
        utcOffset: l?.utcOffset ?? 7,
        elevasiM: (l?.elevasiM ?? 0).toDouble(),
      );
      return '${h.hari} ${h.namaBulanH} ${h.tahunH} H';
    } catch (_) {
      return '-';
    }
  }

  String _jarak(DateTime t) {
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final d = DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(hariIni.year, hariIni.month, hariIni.day)).inDays;
    if (d == 0) return 'Hari ini';
    if (d > 0) return '$d hari lagi';
    return '${-d} hari lalu';
  }

  Future<void> _pilihTanggal() async {
    final t = await showDatePicker(
      context: context,
      initialDate: _wafat,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      helpText: 'Tanggal wafat',
    );
    if (t != null) setState(() => _wafat = t);
  }

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final aksen = gelap ? AppColors.primaryDark : AppColors.emerald;
    final efektif = HitunganWafatService.hariWafatEfektif(_wafat, setelahMaghrib: _setelahMaghrib);
    final hasil = HitunganWafatService.hitung(_wafat, setelahMaghrib: _setelahMaghrib);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hitungan Wafat'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'baru') _baru();
              if (v == 'cadang') _cadangkan();
              if (v == 'pulih') _pulihkan();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'baru', child: Text('Catatan baru')),
              PopupMenuItem(value: 'cadang', child: Text('Cadangkan (kirim ke WA/Drive)')),
              PopupMenuItem(value: 'pulih', child: Text('Pulihkan dari cadangan')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _namaCtrl,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nama almarhum/almarhumah',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('Tanggal wafat', style: AppTypography.bodyMd(color: Colors.grey)),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: _pilihTanggal,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: aksen.withValues(alpha: 0.5)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.event_rounded, color: aksen),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${HitunganWafatService.hariDari(_wafat)} ${HijriService.hitungPasaran(_wafat)}, ${_masehi(_wafat)}',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text('Ubah', style: TextStyle(color: aksen, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _setelahMaghrib,
                        onChanged: (v) => setState(() => _setelahMaghrib = v),
                        title: const Text('Wafat setelah Maghrib'),
                        subtitle: Text(
                          _setelahMaghrib
                              ? 'Dihitung mulai malam ${HitunganWafatService.hariDari(efektif)} ${HijriService.hitungPasaran(efektif)} (${_masehi(efektif)})'
                              : 'Malam hari sudah masuk hari berikutnya',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text('Tanggal Hijriah wafat: ${_hijri(efektif)}', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _simpan,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_idAktif == null ? 'Simpan catatan' : 'Simpan perubahan'),
                        ),
                      ),
                      if (_idAktif != null) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _pasangPengingat,
                            icon: const Icon(Icons.alarm_add_rounded),
                            label: const Text('Pasang alarm pengingat 3, 7, 40, 100 ... nyewu'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_catatan.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: Text('Catatan tersimpan (${_catatan.length})', style: AppTypography.headlineMd())),
                    TextButton.icon(
                      onPressed: _cadangkan,
                      icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: const Text('Cadangkan'),
                    ),
                  ],
                ),
                for (final c in _catatan)
                  Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    color: c.id == _idAktif ? aksen.withValues(alpha: 0.12) : null,
                    child: ListTile(
                      onTap: () => _buka(c),
                      title: Text(c.nama, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        'Wafat ${HitunganWafatService.hariDari(c.tanggalWafat)} ${HijriService.hitungPasaran(c.tanggalWafat)}, '
                        '${_masehi(c.tanggalWafat)}${c.setelahMaghrib ? ' (malam)' : ''}\n${_acaraBerikutnya(c)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Hapus',
                        onPressed: () => _hapus(c),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              Text(
                _namaCtrl.text.trim().isEmpty ? 'Hasil hitungan' : 'Hitungan untuk ${_namaCtrl.text.trim()}',
                style: AppTypography.headlineMd(),
              ),
              const SizedBox(height: 6),
              for (final h in hasil) _kartuAcara(h, aksen, gelap),
              const SizedBox(height: 6),
              Text(
                'Hari wafat dihitung hari ke-1. Rumus: 3 hari lusarlu, 7 hari tusaro, '
                '40 hari masarma, 100 hari rosarma, pendak pisan patsarpat, '
                'pendak pindo jisarlu, nyewu nemsarma (hari ke-n, pasaran ke-n '
                'dari hari & pasaran wafat). Tanggal biasanya diperingati mulai '
                'malam sebelumnya (setelah Maghrib).',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.5),
              ),
              const SizedBox(height: 12),
              const WatermarkFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kartuAcara(HasilAcaraWafat h, Color aksen, bool gelap) {
    final lewat = h.tanggal.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));
    final malam = DateTime(h.tanggal.year, h.tanggal.month, h.tanggal.day - 1);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 62,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: aksen.withValues(alpha: lewat ? 0.08 : 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(h.acara.keterangan.split(' ').first,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: aksen)),
                  Text(h.acara.keterangan.split(' ').last, style: TextStyle(fontSize: 11, color: aksen)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(h.acara.nama,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      ),
                      Text(_jarak(h.tanggal),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: lewat ? Colors.grey : AppColors.gold,
                            fontWeight: FontWeight.w600,
                          )),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${h.hari} ${h.pasaran}, ${_masehi(h.tanggal)}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  Text(_hijri(h.tanggal), style: TextStyle(fontSize: 12.5, color: gelap ? Colors.white70 : Colors.black54)),
                  Text(
                    'Malam ${h.hari} ${h.pasaran} = ${HitunganWafatService.hariDari(malam)} sore, '
                    '${_masehi(malam)} · rumus ${h.acara.rumus}',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
