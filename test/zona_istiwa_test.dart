import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart';
import 'package:pencari_kecamatan/services/hisab_service.dart';
import 'package:pencari_kecamatan/services/prayer_settings_service.dart';
import 'package:pencari_kecamatan/services/home_widget_sync_service.dart';

void main() {
  test('zona Istiwa Kediri (bujur 111,99) dengan EoT +8,5 menit', () {
    // 111,9929 x 4 = 447,97 menit; + 8,5 = 456,47 -> 456 = 07:36
    expect(HomeWidgetSyncService.zonaIstiwa(111.9929, 8.5), 'GMT+07:36');
  });
  test('bujur barat menghasilkan tanda minus', () {
    expect(HomeWidgetSyncService.zonaIstiwa(-74.0, 0), 'GMT-04:56');
  });

  test('baris data harian widget sesuai format yang dibaca Kotlin', () {
    final t = DateTime(2026, 12, 8);
    final h = HijriService.instance.konversi(t, lat: -7.8177, lng: 111.9929, utcOffset: 7);
    final jadwal = HisabService.hitung(tanggal: t, lat: -7.8177, lng: 111.9929, elevasiM: 106, utcOffset: 7,
        sudutIsya: PrayerSettingsService.defaultSudutIsya, sudutSubuh: PrayerSettingsService.defaultSudutSubuh,
        ihtiyathMenit: PrayerSettingsService.defaultIhtiyath);
    final b = HomeWidgetSyncService.barisHarian(t, h, jadwal);
    final p = b.split('#');
    expect(p.length, 6);
    expect(p[5], ''); // 8 Des 2026 bukan hari libur
    expect(p[0], '2026-12-08');
    expect(p[3], '${h.tahunH}');
    final entri = p[4].split(';');
    expect(entri.length, jadwal.length);
    // Jam "HH:mm" naik berurutan -> Kotlin bisa membandingkan sebagai teks.
    final jam = entri.map((e) => e.split('|')[1]).toList();
    expect(jam.every((j) => RegExp(r'^\d\d:\d\d$').hasMatch(j)), true);
    expect([...jam]..sort(), jam);
  });

  test('baris data harian memuat nama hari libur nasional', () {
    final t = DateTime(2026, 12, 25);
    final h = HijriService.instance.konversi(t, lat: -7.8177, lng: 111.9929, utcOffset: 7);
    final jadwal = HisabService.hitung(tanggal: t, lat: -7.8177, lng: 111.9929, elevasiM: 106, utcOffset: 7,
        sudutIsya: PrayerSettingsService.defaultSudutIsya, sudutSubuh: PrayerSettingsService.defaultSudutSubuh,
        ihtiyathMenit: PrayerSettingsService.defaultIhtiyath);
    final p = HomeWidgetSyncService.barisHarian(t, h, jadwal).split('#');
    expect(p.length, 6);
    expect(p[5], 'Kelahiran Yesus Kristus');
  });

  test('data harian 100 hari cukup cepat dihitung', () {
    final sw = Stopwatch()..start();
    for (var i = 0; i < HomeWidgetSyncService.hariHarian; i++) {
      final t = DateTime(2026, 12, 18 + i);
      final h = HijriService.instance.konversi(t, lat: -7.8177, lng: 111.9929, utcOffset: 7);
      final jadwal = HisabService.hitung(tanggal: t, lat: -7.8177, lng: 111.9929, elevasiM: 106, utcOffset: 7,
          sudutIsya: PrayerSettingsService.defaultSudutIsya, sudutSubuh: PrayerSettingsService.defaultSudutSubuh,
          ihtiyathMenit: PrayerSettingsService.defaultIhtiyath);
      HomeWidgetSyncService.barisHarian(t, h, jadwal);
    }
    // ignore: avoid_print
    print('100 hari: ${sw.elapsedMilliseconds} ms');
    expect(sw.elapsedMilliseconds, lessThan(5000));
  });
}
