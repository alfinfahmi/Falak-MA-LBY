import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/kompas_service.dart';

void main() {
  double arah(List<double> a, List<double> m, int r) => KompasService.hitungArah(a, m, r)!;
  double dekat(double d) => ((d + 180) % 360) - 180; // 359.9 -> -0.1

  test('HP mendatar, atas layar ke Utara = 0, ke Timur = 90', () {
    expect(dekat(arah([0, 0, 9.8], [0, 30, 15], 0)), closeTo(0, 0.5));
    // Sumbu Y (atas layar) menghadap Timur -> Utara ada di arah -X perangkat.
    expect(arah([0, 0, 9.8], [-30, 0, 15], 0), closeTo(90, 0.5));
  });

  test('rotasi layar 90 derajat dikoreksi (tablet/HP lipat)', () {
    // Atas layar = sumbu -X perangkat; Utara di -X -> 0 derajat.
    expect(dekat(arah([0, 0, 9.8], [-30, 0, 15], 1)), closeTo(0, 0.5));
    // Rotasi 270: atas layar = +X; Utara di -X -> 180.
    expect(arah([0, 0, 9.8], [-30, 0, 15], 3), closeTo(180, 0.5));
  });

  test('HP tegak memakai arah belakang HP, tidak melompat 180', () {
    // Tegak (gravitasi di sumbu Y), belakang HP (-Z) menghadap Utara.
    expect(dekat(arah([0, 9.8, 0], [0, 15, -30], 0)), closeTo(0, 0.5));
    // Sedikit lebih miring dari ambang tetap konsisten (~0).
    expect(dekat(arah([0, 9.0, 3.9], [0, 23, -24], 0)).abs(), lessThan(5));
  });
}
