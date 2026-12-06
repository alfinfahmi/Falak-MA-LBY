import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart' show KriteriaImkanRukyat;
import 'package:pencari_kecamatan/services/hisab_detail.dart';

/// MABIMS 2021: tinggi hilal MINIMAL 3°, elongasi MINIMAL 6,4° (>=), dan
/// ijtimak harus sebelum ghurub (usia hilal > 0) -- sama dgn mesin Python.
void main() {
  const m = KriteriaImkanRukyat.mabims2021;
  test('tepat 3,000° dan 6,400° memenuhi (>=)', () {
    expect(cekKriteriaImkanRukyat(m, tinggiMari: 3.0, elongasi: 6.4, usiaHilalJam: 5), isTrue);
  });
  test('2,999° tidak memenuhi', () {
    expect(cekKriteriaImkanRukyat(m, tinggiMari: 2.999, elongasi: 7, usiaHilalJam: 5), isFalse);
  });
  test('elongasi 6,399° tidak memenuhi', () {
    expect(cekKriteriaImkanRukyat(m, tinggiMari: 4, elongasi: 6.399, usiaHilalJam: 5), isFalse);
  });
  test('ghurub sebelum ijtimak (usia <= 0) tidak memenuhi', () {
    expect(cekKriteriaImkanRukyat(m, tinggiMari: 4, elongasi: 7, usiaHilalJam: -0.1), isFalse);
    expect(cekKriteriaImkanRukyat(m, tinggiMari: 4, elongasi: 7, usiaHilalJam: 0), isFalse);
  });
  test('kriteria irtifa 2° + 8 jam memakai >=', () {
    expect(cekKriteriaImkanRukyat(KriteriaImkanRukyat.irtifa2UsiaHilal8Jam,
        tinggiMari: 2.0, elongasi: 0, usiaHilalJam: 8.0), isTrue);
  });
}
