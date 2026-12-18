import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:pencari_kecamatan/models/kecamatan_model.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart';
import 'package:pencari_kecamatan/services/pengingat_ibadah_service.dart';

List<String> kunci(int hari, int bulan, int weekday) =>
    PengingatIbadahService.acaraPada(hari: hari, bulanH: bulan, weekday: weekday).map((a) => a.nama).toList();

void main() {
  test('puasa sunnah tidak diingatkan di Ramadhan & hari haram', () {
    expect(kunci(14, 9, DateTime.monday), isEmpty);
    expect(kunci(1, 10, DateTime.thursday), ['Idul Fitri (malam takbiran)']);
    expect(kunci(13, 12, DateTime.monday), isEmpty); // tasyrik, bukan Ayyamul Bidh
    expect(kunci(11, 12, DateTime.tuesday), ['Hari tasyrik, haram berpuasa']);
  });

  test('acara tetap', () {
    expect(kunci(9, 12, DateTime.friday), ['Puasa Arafah']);
    expect(kunci(10, 1, DateTime.monday), ['Puasa Asyura', 'Puasa Senin']);
    expect(kunci(14, 8, DateTime.wednesday), ["Puasa Ayyamul Bidh (tanggal 14)"]);
    expect(kunci(15, 8, DateTime.thursday),
        ['Puasa Ayyamul Bidh (tanggal 15)', 'Puasa Kamis', "Nisfu Sya'ban (malam ini malam nisfu)"]);
    expect(kunci(2, 10, DateTime.saturday), ['Mulai puasa 6 hari Syawal']);
    expect(kunci(12, 3, DateTime.sunday), ['Maulid Nabi Muhammad SAW']);
  });

  test('kalender aplikasi: Arafah & Asyura dalam setahun ke depan (Kediri)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await HijriService.muatTabelIjtimak();
    final mulai = DateTime(2026, 12, 18);
    for (var d = 0; d < 400; d++) {
      final t = DateTime(mulai.year, mulai.month, mulai.day + d);
      final h = HijriService.instance.konversi(t, lat: -7.8, lng: 112.0, utcOffset: 7, elevasiM: 70);
      final a = PengingatIbadahService.acaraPada(hari: h.hari, bulanH: h.bulanH, weekday: t.weekday)
          .where((e) => e.kunci != 'senin_kamis' && e.kunci != 'ayyamul_bidh')
          .map((e) => e.nama);
      if (a.isNotEmpty) print('${t.toIso8601String().substring(0, 10)}  ${h.label}: ${a.join(', ')}');
    }
  });

  test('susun jadwal 60 hari: malam sebelumnya + sahur', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Hive.init(Directory.systemTemp.createTempSync('pengingat').path);
    final s = PengingatIbadahService.instance;
    await s.setSahur(true);
    final lokasi = KecamatanModel(id: 'x', kecamatan: 'Mojo', kabupaten: 'Kediri', provinsi: 'Jawa Timur',
        lat: -7.8, lng: 112.0, latDms: null, lngDms: null, elevasiM: 70, zonaWaktu: 'WIB', utcOffset: 7);
    final j = await s.susunJadwal(lokasi);
    expect(j, isNotEmpty);
    for (final e in j.take(12)) {
      print('${e.waktu}  [${e.id}] ${e.judul} | ${e.isi}');
    }
    final now = DateTime.now();
    expect(j.every((e) => e.waktu.isAfter(now)), isTrue);
    expect(j.map((e) => e.id).toSet().length, j.length);
    // Senin-Kamis bawaan mati.
    expect(j.any((e) => e.judul.contains('Senin') || e.judul.contains('Kamis')), isFalse);
  });
}
