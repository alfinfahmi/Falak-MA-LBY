import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart';
import 'package:pencari_kecamatan/services/hitungan_wafat_service.dart';
import 'package:pencari_kecamatan/services/catatan_wafat_service.dart';

void main() {
  const urutHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];
  const urutPasaran = ['Legi', 'Pahing', 'Pon', 'Wage', 'Kliwon'];
  const angka = {'ji': 1, 'ro': 2, 'lu': 3, 'pat': 4, 'ma': 5, 'nem': 6, 'tu': 7};

  (int, int) bacaRumus(String r) {
    // mis. lusarlu = lu-sar-lu, tusaro = tu-sa-ro, patsarpat = pat-sar-pat.
    final m = RegExp(r'^(ji|ro|lu|pat|ma|nem|tu)sar?(ji|ro|lu|pat|ma|nem|tu)$').firstMatch(r)!;
    return (angka[m.group(1)]!, angka[m.group(2)]!);
  }

  test('setiap acara cocok dengan rumus hari-pasaran', () {
    for (final wafat in [DateTime(2026, 12, 8), DateTime(2025, 3, 1), DateTime(2024, 2, 29)]) {
      final hariW = urutHari.indexOf(HitunganWafatService.hariDari(wafat));
      final pasW = urutPasaran.indexOf(HijriService.hitungPasaran(wafat));
      for (final h in HitunganWafatService.hitung(wafat)) {
        final (nh, np) = bacaRumus(h.acara.rumus);
        expect(urutHari.indexOf(h.hari), (hariW + nh - 1) % 7, reason: '${h.acara.nama} hari');
        expect(urutPasaran.indexOf(h.pasaran), (pasW + np - 1) % 5, reason: '${h.acara.nama} pasaran');
      }
    }
  });

  test('wafat setelah Maghrib bergeser sehari', () {
    final a = HitunganWafatService.hitung(DateTime(2026, 12, 8));
    final b = HitunganWafatService.hitung(DateTime(2026, 12, 8), setelahMaghrib: true);
    expect(b.first.tanggal.difference(a.first.tanggal).inDays, 1);
    expect(a[1].tanggal, DateTime(2026, 12, 14)); // 7 hari
  });

  test('teks cadangan catatan wafat bisa dipulihkan', () {
    final data = [
      CatatanWafat(id: 'a1', nama: "Mbah Siti 'Aisyah", tanggalWafat: DateTime(2026, 12, 8), setelahMaghrib: true, keterangan: 'Kediri'),
      CatatanWafat(id: 'b2', nama: 'Bapak Ahmad', tanggalWafat: DateTime(1999, 1, 31)),
    ];
    final teks = 'Cadangan:\n${CatatanWafatService.keTeksCadangan(data)}\nTerima kasih';
    final balik = CatatanWafatService.dariTeksCadangan(teks);
    expect(balik.length, 2);
    expect(balik[0].nama, "Mbah Siti 'Aisyah");
    expect(balik[0].setelahMaghrib, true);
    expect(balik[1].tanggalWafat, DateTime(1999, 1, 31));
  });
}
