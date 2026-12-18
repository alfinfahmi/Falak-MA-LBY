import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../services/pengingat_ibadah_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_button.dart';

/// Pengaturan pengingat puasa sunnah & hari besar Islam (18 Des 2026).
class PengingatIbadahScreen extends StatefulWidget {
  const PengingatIbadahScreen({super.key});

  @override
  State<PengingatIbadahScreen> createState() => _PengingatIbadahScreenState();
}

class _PengingatIbadahScreenState extends State<PengingatIbadahScreen> {
  final _service = PengingatIbadahService.instance;
  bool _loading = true;
  bool _aktif = false;
  bool _sahur = false;
  int _jamMalam = 20 * 60;
  int _jamSahur = 3 * 60;
  final Map<String, bool> _pilihan = {};
  List<PengingatTerjadwal>? _pratinjau;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final aktif = await _service.isAktif();
    final sahur = await _service.isSahur();
    final jamMalam = await _service.getJamMalam();
    final jamSahur = await _service.getJamSahur();
    final pilihan = {for (final p in PengingatIbadahService.daftarPilihan) p.kunci: await _service.isPilihanAktif(p)};
    if (!mounted) return;
    setState(() {
      _aktif = aktif;
      _sahur = sahur;
      _jamMalam = jamMalam;
      _jamSahur = jamSahur;
      _pilihan.addAll(pilihan);
      _loading = false;
    });
    _muatPratinjau();
  }

  Future<void> _muatPratinjau() async {
    final lokasi = _service.lokasiTerakhir;
    if (lokasi == null) {
      if (mounted) setState(() => _pratinjau = const []);
      return;
    }
    final j = await _service.susunJadwal(lokasi);
    if (mounted) setState(() => _pratinjau = j);
  }

  /// Simpan lalu jadwalkan ulang & perbarui pratinjau.
  Future<void> _setelahUbah() async {
    await _service.jadwalkanUlang();
    await _muatPratinjau();
  }

  Future<void> _toggleAktif(bool v) async {
    if (v) {
      if (kIsWeb) {
        _pesan('Pengingat belum tersedia di versi web -- gunakan aplikasi Android/iOS.');
        return;
      }
      if (!await _service.aktifkan()) {
        _pesan('Izin notifikasi ditolak. Aktifkan lewat pengaturan HP.');
        return;
      }
    } else {
      await _service.matikan();
    }
    setState(() => _aktif = v);
  }

  void _pesan(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<int?> _pilihJam(int menit) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: menit ~/ 60, minute: menit % 60),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Widget _judul(String s) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text(s, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      );

  Widget _barisPilihan(PilihanPengingat p) => CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        activeColor: AppColors.emerald,
        title: Text(p.nama),
        subtitle: Text(p.keterangan),
        value: _pilihan[p.kunci] ?? p.bawaan,
        onChanged: (v) async {
          await _service.setPilihan(p, v!);
          setState(() => _pilihan[p.kunci] = v);
          await _setelahUbah();
        },
      );

  static const _namaBulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  Widget _barisPratinjau(PengingatTerjadwal j) {
    final w = j.waktu;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(j.sahur ? Icons.wb_twilight_rounded : Icons.nightlight_round, color: AppColors.emerald),
      title: Text(j.judul),
      subtitle: Text('Berbunyi ${w.day} ${_namaBulan[w.month - 1]} ${w.year}, '
          '${PengingatIbadahService.formatJam(w.hour * 60 + w.minute)}\n${j.isi}'),
      isThreeLine: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final abu = TextStyle(color: Colors.grey.shade600, fontSize: 12.5);
    final puasa = PengingatIbadahService.daftarPilihan.where((p) => p.jenis == JenisAcara.puasa);
    final besar = PengingatIbadahService.daftarPilihan.where((p) => p.jenis == JenisAcara.hariBesar);
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: false,
          centerTitle: true,
          title: const Text('Pengingat Puasa & Hari Besar'),
          actions: const [HomeButton()]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pengingat Puasa Sunnah & Hari Besar Islam'),
                  subtitle: const Text('Notifikasi malam sebelumnya, mengikuti kalender Hijriah aplikasi'),
                  value: _aktif,
                  activeColor: AppColors.emerald,
                  onChanged: _toggleAktif,
                ),
                const Divider(height: 24),
                Opacity(
                  opacity: _aktif ? 1 : 0.4,
                  child: IgnorePointer(
                    ignoring: !_aktif,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.nightlight_round),
                          title: const Text('Jam pengingat (malam sebelumnya)'),
                          trailing: Text(PengingatIbadahService.formatJam(_jamMalam),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          onTap: () async {
                            final m = await _pilihJam(_jamMalam);
                            if (m == null) return;
                            await _service.setJamMalam(m);
                            setState(() => _jamMalam = m);
                            await _setelahUbah();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppColors.emerald,
                          title: const Text('Pengingat sahur'),
                          subtitle: const Text('Diulang dini hari pada hari puasa sunnah'),
                          value: _sahur,
                          onChanged: (v) async {
                            await _service.setSahur(v);
                            setState(() => _sahur = v);
                            await _setelahUbah();
                          },
                        ),
                        if (_sahur)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.wb_twilight_rounded),
                            title: const Text('Jam pengingat sahur'),
                            trailing: Text(PengingatIbadahService.formatJam(_jamSahur),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            onTap: () async {
                              final m = await _pilihJam(_jamSahur);
                              if (m == null) return;
                              await _service.setJamSahur(m);
                              setState(() => _jamSahur = m);
                              await _setelahUbah();
                            },
                          ),
                        _judul('Puasa Sunnah'),
                        Text(
                          'Tidak ada pengingat puasa sunnah di bulan Ramadhan dan pada hari yang haram berpuasa '
                          '(1 Syawal, 10-13 Dzulhijjah), termasuk Ayyamul Bidh 13 Dzulhijjah.',
                          style: abu,
                        ),
                        for (final p in puasa) _barisPilihan(p),
                        _judul('Hari Besar Islam'),
                        for (final p in besar) _barisPilihan(p),
                        if (!kIsWeb) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.notifications_active_outlined),
                            label: const Text('Contoh notifikasi'),
                            onPressed: _service.uji,
                          ),
                        ],
                        _judul('Jadwal Terdekat'),
                        if (_pratinjau == null)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_service.lokasiTerakhir == null)
                          Text('Lokasi belum diketahui. Buka Beranda sampai waktu shalat tampil, lalu kembali ke sini.',
                              style: abu)
                        else if (_pratinjau!.isEmpty)
                          Text('Tidak ada pengingat dalam ${PengingatIbadahService.jumlahHari} hari ke depan.', style: abu)
                        else
                          for (final j in _pratinjau!.take(8)) _barisPratinjau(j),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 32),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Catatan: tanggal Hijriah mengikuti kalender aplikasi (hisab, sesuai metode & kriteria yang '
                    'dipilih, lokasi Beranda), jadi bisa berbeda satu hari dari penetapan resmi. Awal Ramadhan, '
                    'Syawal dan Dzulhijjah tetap mengikuti sidang isbat. Pengingat dijadwalkan '
                    '${PengingatIbadahService.jumlahHari} hari ke depan dan diperbarui setiap aplikasi dibuka.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5, height: 1.4),
                  ),
                ),
              ],
            ),
    );
  }
}
