import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:pencari_kecamatan/services/catatan_wafat_service.dart';
import 'package:pencari_kecamatan/services/kegiatan_service.dart';

void main() {
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('kegiatan_test').path);
  });

  test('id notifikasi kegiatan stabil & di atas rentang adzan', () {
    final a = KegiatanService.idNotifikasi('1733650000000000');
    expect(a, KegiatanService.idNotifikasi('1733650000000000'));
    expect(a >= KegiatanService.idNotifAwal, true);
    expect(a <= 0x7FFFFFFF, true);
    expect(KegiatanService.idNotifikasi('lain') == a, false);
  });

  test('simpan, cari per tanggal, hapus sumber', () async {
    final s = KegiatanService.instance;
    await s.simpan(Kegiatan(id: 'k1', tanggal: DateTime(2026, 12, 20), judul: 'Rapat', menitPengingat: 450), jadwalkan: false);
    await s.simpan(Kegiatan(id: 'w:1', tanggal: DateTime(2026, 12, 20), judul: 'Mitung dina', sumber: 'wafat:1'), jadwalkan: false);
    expect((await s.padaTanggal(DateTime(2026, 12, 20))).length, 2);
    expect((await s.tanggalBerkegiatan()).contains('2026-12-20'), true);
    final k = (await s.padaTanggal(DateTime(2026, 12, 20))).firstWhere((e) => e.id == 'k1');
    expect(k.waktuPengingat, DateTime(2026, 12, 20, 7, 30));
    await s.hapusSumber('wafat:1');
    expect((await s.padaTanggal(DateTime(2026, 12, 20))).length, 1);
  });

  test('cadangan memuat kegiatan', () {
    final teks = CatatanWafatService.keTeksCadangan(const [], kegiatan: [
      Kegiatan(id: 'x', tanggal: DateTime(2027, 1, 2), judul: 'Haul', catatan: 'di masjid', menitPengingat: 60),
    ]);
    final b = CatatanWafatService.bacaCadangan(teks);
    expect(b.wafat, isEmpty);
    expect(b.kegiatan.single.judul, 'Haul');
    expect(b.kegiatan.single.menitPengingat, 60);
    // Cadangan lama (tanpa kunci kegiatan) tetap terbaca.
    expect(CatatanWafatService.bacaCadangan(CatatanWafatService.keTeksCadangan(const [])).kegiatan, isEmpty);
  });

  test('jam acara & lokasi tersimpan dan masuk isi notifikasi', () {
    final k = Kegiatan(
      id: 'x', tanggal: DateTime(2026, 12, 17), judul: 'Pengajian',
      catatan: 'Bawa kitab', menitPengingat: 7 * 60, menitAcara: 19 * 60 + 30, lokasi: 'Masjid Al-Falah',
    );
    final b = Kegiatan.fromJson(k.toJson());
    expect(b.menitAcara, 19 * 60 + 30);
    expect(b.lokasi, 'Masjid Al-Falah');
    expect(b.isiNotifikasi, 'Jam 19:30 \u2022 Masjid Al-Falah \u2022 Bawa kitab');
    // Data lama tanpa kolom baru tetap terbaca.
    final lama = Kegiatan.fromJson({'id': 'y', 'tanggal': '2026-12-17', 'judul': 'A'});
    expect(lama.menitAcara, isNull);
    expect(lama.lokasi, '');
  });
}
