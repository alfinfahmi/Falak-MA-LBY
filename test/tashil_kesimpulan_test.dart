import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart';
import 'package:pencari_kecamatan/services/hisab_tashilul_amtsilah_service.dart';
import 'package:pencari_kecamatan/services/tashilul_amtsilah_adapter.dart';

/// Kesimpulan awal bulan tab Tashil: pilihan tanggal hisab 27-30 & Otomatis,
/// termasuk status "Tanggal Hisab Terlalu Lambat". Markaz Lirboyo (WIB).
void main() {
  const lat = -7.8127, lng = 112.0008, elev = 70.0;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await HisabTashilulAmtsilahService.instance.muatDataAwal();
  });

  KesimpulanTashil k(int tahunH, int bulanH, int? tgl) => TashilulAmtsilahAdapter.kesimpulan(
        tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elev, utcOffset: 7,
        kriteria: KriteriaImkanRukyat.mabims2021, tanggalHisabManual: tgl,
      );

  group('Rajab 1448 (ijtimak 9 Des 2026)', () {
    test('pilihan 30 -> Terlalu Lambat, dihitung ulang dari ghurub 9 Des', () {
      final r = k(1448, 7, 30);
      expect(r.belumIjtimak, isFalse);
      expect(r.terlambat, isTrue);
      expect(r.usiaHilalJam, greaterThan(48));
      expect(r.tanggalKoreksi, 28);
      expect(r.hariKoreksi, DateTime(2026, 12, 9));
      // Elongasi Tashil 6,39° < 6,4° -> istikmal -> Jumat 11 Des 2026.
      expect(r.memenuhi, isFalse);
      expect(r.awalBulan, DateTime(2026, 12, 11));
      expect(r.awalBulan!.weekday, DateTime.friday);
    });
    test('pilihan 27 -> Belum Ijtimak (tanpa tanggal awal bulan)', () {
      final r = k(1448, 7, 27);
      expect(r.belumIjtimak, isTrue);
      expect(r.awalBulan, isNull);
    });
    test('Otomatis = ghurub pertama setelah ijtimak (tanggal 28)', () {
      final r = k(1448, 7, null);
      expect(r.tanggalHisab, 28);
      expect(r.belumIjtimak || r.terlambat, isFalse);
      expect(r.awalBulan, DateTime(2026, 12, 11));
    });
  });

  group("Sya'ban 1448 (ijtimak 8 Jan 2027)", () {
    test('pilihan 30 -> Terlalu Lambat, awal bulan Sabtu 9 Jan 2027', () {
      final r = k(1448, 8, 30);
      expect(r.terlambat, isTrue);
      expect(r.tanggalKoreksi, 29);
      expect(r.hariKoreksi, DateTime(2027, 1, 8));
      expect(r.memenuhi, isTrue);
      expect(r.awalBulan, DateTime(2027, 1, 9));
      expect(r.awalBulan!.weekday, DateTime.saturday);
    });
    test('pilihan 28 -> Belum Ijtimak; Otomatis -> tanggal 29', () {
      expect(k(1448, 8, 28).belumIjtimak, isTrue);
      final o = k(1448, 8, null);
      expect(o.tanggalHisab, 29);
      expect(o.terlambat, isFalse);
      expect(o.awalBulan, DateTime(2027, 1, 9));
    });
  });

  test('1440-1460 H: Otomatis tak pernah "Belum Ijtimak", pilihan manual memberi awal bulan yg sama', () {
    for (var th = 1440; th <= 1460; th++) {
      for (var b = 1; b <= 12; b++) {
        final oto = k(th, b, null);
        expect(oto.belumIjtimak, isFalse, reason: '$th/$b');
        for (final t in [27, 28, 29, 30]) {
          final m = k(th, b, t);
          if (m.belumIjtimak) continue;
          expect(m.awalBulan, oto.awalBulan, reason: '$th/$b pilihan $t');
        }
      }
    }
  });
}
