import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../services/adzan_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_button.dart';
import 'pengingat_ibadah_screen.dart';

class AdzanSettingsScreen extends StatefulWidget {
  const AdzanSettingsScreen({super.key});

  @override
  State<AdzanSettingsScreen> createState() => _AdzanSettingsScreenState();
}

class _AdzanSettingsScreenState extends State<AdzanSettingsScreen> {
  final _service = AdzanNotificationService.instance;
  bool _aktif = false;
  VolumeAdzan _volume = VolumeAdzan.normal;
  bool _loading = true;
  bool? _alarmTepat;
  int _suara = 1;
  int _suaraSubuh = 1;
  bool _iqomah = false;
  int _iqomahMenit = 10;
  List<ModeBunyi> _mode = [for (final w in AdzanNotificationService.daftarWaktu) w.bawaan];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final aktif = await _service.isAktif();
    final volume = await _service.getVolume();
    final tepat = kIsWeb ? null : await _service.bolehAlarmTepat();
    final suara = await _service.getSuara();
    final suaraSubuh = await _service.getSuara(subuh: true);
    final iqomah = await _service.isIqomahAktif();
    final iqomahMenit = await _service.getIqomahMenit();
    final mode = [for (final w in AdzanNotificationService.daftarWaktu) await _service.getMode(w)];
    if (!mounted) return;
    setState(() {
      _mode = mode;
      _suara = suara;
      _suaraSubuh = suaraSubuh;
      _iqomah = iqomah;
      _iqomahMenit = iqomahMenit;
      _alarmTepat = tepat;
      _aktif = aktif;
      _volume = volume;
      _loading = false;
    });
  }

  Future<void> _toggleAktif(bool value) async {
    if (value) {
      if (kIsWeb) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notifikasi adzan belum tersedia di versi web -- gunakan aplikasi Android/iOS.')),
          );
        }
        return;
      }
      final berhasil = await _service.aktifkan();
      if (!berhasil) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Izin notifikasi ditolak. Aktifkan lewat pengaturan HP.')),
          );
        }
        return;
      }
    } else {
      await _service.matikan();
    }
    setState(() => _aktif = value);
  }

  Future<void> _ubahVolume(VolumeAdzan v) async {
    await _service.setVolume(v);
    setState(() => _volume = v);
    await _service.jadwalkanUlang();
  }

  Future<void> _ubahSuara(int i, {bool subuh = false}) async {
    await _service.setSuara(i, subuh: subuh);
    setState(() => subuh ? _suaraSubuh = i : _suara = i);
    await _service.jadwalkanUlang();
  }

  static const _labelMode = {
    ModeBunyi.pengumuman: 'Pengumuman',
    ModeBunyi.adzan: 'Adzan penuh',
    ModeBunyi.nada: 'Nada HP',
    ModeBunyi.mati: 'Mati',
  };

  Future<void> _ubahMode(int i, ModeBunyi m) async {
    await _service.setMode(AdzanNotificationService.daftarWaktu[i], m);
    setState(() => _mode[i] = m);
    await _service.jadwalkanUlang();
  }

  Widget _barisWaktu(int i) {
    final w = AdzanNotificationService.daftarWaktu[i];
    final m = _mode[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(w.nama, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child: DropdownButton<ModeBunyi>(
              value: m,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              items: [
                for (final pilihan in ModeBunyi.values)
                  if (w.fardhu || pilihan != ModeBunyi.adzan)
                    DropdownMenuItem(value: pilihan, child: Text(_labelMode[pilihan]!)),
              ],
              onChanged: (v) => _ubahMode(i, v!),
            ),
          ),
          IconButton(
            tooltip: 'Dengarkan',
            icon: const Icon(Icons.play_circle_outline),
            onPressed: kIsWeb || m == ModeBunyi.mati
                ? null
                : () => switch (m) {
                      ModeBunyi.pengumuman => _service.dengarkanPengumuman(w),
                      ModeBunyi.adzan => _service.dengarkan(i == 1 ? _suaraSubuh : _suara),
                      _ => _service.dengarkan(0),
                    },
          ),
        ],
      ),
    );
  }

  Widget _pilihSuara(String judul, int nilai, {bool subuh = false}) {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            value: nilai,
            isExpanded: true,
            decoration: InputDecoration(labelText: judul, border: const OutlineInputBorder(), isDense: true),
            items: [
              for (var i = 0; i < AdzanNotificationService.daftarSuara.length; i++)
                DropdownMenuItem(value: i, child: Text(AdzanNotificationService.daftarSuara[i])),
            ],
            onChanged: (v) => _ubahSuara(v!, subuh: subuh),
          ),
        ),
        IconButton(
          tooltip: 'Dengarkan',
          icon: const Icon(Icons.play_circle_outline),
          onPressed: kIsWeb ? null : () => _service.dengarkan(nilai),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, centerTitle: true, title: const Text('Notifikasi Adzan'), actions: [HomeButton()]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  title: const Text('Pemberitahuan Waktu Shalat'),
                  subtitle: const Text('Imsak, Subuh, Terbit, Dhuha, Dzuhur, Ashar, Maghrib, Isya\''),
                  value: _aktif,
                  activeColor: AppColors.emerald,
                  onChanged: _toggleAktif,
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: Icon(Icons.event_available_rounded, color: AppColors.emerald),
                  title: const Text('Pengingat Puasa Sunnah & Hari Besar'),
                  subtitle: const Text('Senin-Kamis, Ayyamul Bidh, Arafah, Asyura, Maulid, dll.'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const PengingatIbadahScreen())),
                ),
                const Divider(height: 32),
                Opacity(
                  opacity: _aktif ? 1 : 0.4,
                  child: IgnorePointer(
                    ignoring: !_aktif,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Volume', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(
                          'Aplikasi tidak bisa mengatur volume secara langsung (dibatasi sistem Android/iOS) -- '
                          'pilihan ini menentukan penggeser volume HP mana yang dipakai.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                        ),
                        const SizedBox(height: 12),
                        RadioListTile<VolumeAdzan>(
                          title: const Text('Normal'),
                          subtitle: const Text('Mengikuti volume Notifikasi HP'),
                          value: VolumeAdzan.normal,
                          groupValue: _volume,
                          activeColor: AppColors.emerald,
                          onChanged: (v) => _ubahVolume(v!),
                        ),
                        RadioListTile<VolumeAdzan>(
                          title: const Text('Keras'),
                          subtitle: const Text('Mengikuti volume Alarm HP -- lebih keras, bisa menembus mode senyap'),
                          value: VolumeAdzan.keras,
                          groupValue: _volume,
                          activeColor: AppColors.emerald,
                          onChanged: (v) => _ubahVolume(v!),
                        ),
                        const SizedBox(height: 16),
                        const Text('Bunyi Tiap Waktu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(
                          'Pengumuman = suara singkat, mis. "Waktunya sholat Dzuhur", "Matahari telah terbit". '
                          'Diucapkan dengan suara santri (laki-laki) dari mesin suara Google bahasa Indonesia. '
                          'Bila masih terdengar suara wanita, unduh suara Indonesia di Setelan HP > Text-to-speech > '
                          'Google > Instal data suara > Indonesia, lalu pilih suara laki-laki. Bila HP tidak punya suara '
                          'bahasa Indonesia, diganti nada HP. '
                          'Adzan penuh hanya untuk shalat fardhu. Tombol ▶ memutar contoh.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < AdzanNotificationService.daftarWaktu.length; i++) _barisWaktu(i),
                        const SizedBox(height: 16),
                        const Text('Suara Adzan Penuh', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(
                          'Dipakai untuk waktu yang diatur "Adzan penuh". Ketuk "Hentikan" atau geser notifikasi '
                          'untuk menghentikan.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                        ),
                        const SizedBox(height: 12),
                        _pilihSuara('Dzuhur, Ashar, Maghrib, Isya', _suara),
                        const SizedBox(height: 12),
                        _pilihSuara('Subuh', _suaraSubuh, subuh: true),
                        const SizedBox(height: 16),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Pengingat Iqomah'),
                          subtitle: Text('Bunyi iqomah $_iqomahMenit menit setelah adzan'),
                          value: _iqomah,
                          activeColor: AppColors.emerald,
                          onChanged: (v) async {
                            await _service.setIqomah(aktif: v);
                            setState(() => _iqomah = v);
                            await _service.jadwalkanUlang();
                          },
                        ),
                        if (_iqomah)
                          Row(
                            children: [
                              const Text('Jeda'),
                              Expanded(
                                child: Slider(
                                  value: _iqomahMenit.toDouble(),
                                  min: 1,
                                  max: 30,
                                  divisions: 29,
                                  label: '$_iqomahMenit menit',
                                  onChanged: (v) => setState(() => _iqomahMenit = v.round()),
                                  onChangeEnd: (v) async {
                                    await _service.setIqomah(menit: v.round());
                                    await _service.jadwalkanUlang();
                                  },
                                ),
                              ),
                              IconButton(
                                tooltip: 'Dengarkan iqomah',
                                icon: const Icon(Icons.play_circle_outline),
                                onPressed: kIsWeb ? null : _service.dengarkanIqomah,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (!kIsWeb && _aktif) ...[
                  const Divider(height: 32),
                  if (_alarmTepat == false)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                      title: const Text('Izin "Alarm & pengingat" belum aktif'),
                      subtitle: const Text('Notifikasi tetap muncul tetapi bisa terlambat. Ketuk untuk mengizinkan.'),
                      onTap: () async {
                        await _service.aktifkan();
                        await _muat();
                      },
                    ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Uji notifikasi'),
                    onPressed: () async {
                      final pesan = await _service.uji();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
                      }
                    },
                  ),
                ],
                const Divider(height: 32),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Catatan: notifikasi dijadwalkan untuk 7 hari ke depan dan diperbarui setiap kali '
                    'aplikasi dibuka, jadi tetap berbunyi walau aplikasi tidak dibuka beberapa hari. '
                    'Bila tidak muncul, pastikan notifikasi aplikasi diizinkan dan mode hemat baterai '
                    'tidak membatasi AFLAK (Setelan > Baterai > Tanpa batasan). '
                    'Di iPhone suara adzan memakai nada notifikasi standar.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5, height: 1.4),
                  ),
                ),
              ],
            ),
    );
  }
}
