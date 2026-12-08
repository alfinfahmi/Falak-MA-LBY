import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/models/kecamatan_model.dart';
import 'package:pencari_kecamatan/services/lokasi_pilihan_service.dart';
import 'package:pencari_kecamatan/widgets/location_picker_sheet.dart';

void main() {
  test('koordinat manual: desimal dan DMS', () {
    expect(bacaKoordinat('-7.8123'), closeTo(-7.8123, 1e-9));
    expect(bacaKoordinat('-7,8123'), closeTo(-7.8123, 1e-9));
    expect(bacaKoordinat('7 48 44.28 LS'), closeTo(-7.8123, 1e-4));
    expect(bacaKoordinat("7°48'44.28\" S"), closeTo(-7.8123, 1e-4));
    expect(bacaKoordinat('112 1 30 BT'), closeTo(112.025, 1e-9));
    expect(bacaKoordinat('112.025 BB'), closeTo(-112.025, 1e-9));
    expect(bacaKoordinat('abc'), isNull);
  });

  test('lokasi tersimpan bolak-balik map tanpa kehilangan data', () {
    final k = KecamatanModel(
      id: 'manual_1', kecamatan: 'Masjid Lirboyo', kabupaten: null,
      provinsi: 'Koordinat manual', lat: -7.8123, lng: 112.0251,
      latDms: null, lngDms: null, elevasiM: 87, zonaWaktu: 'WIB', utcOffset: 7,
    );
    final b = LokasiPilihanService.dariMap(LokasiPilihanService.keMap(k))!;
    expect(b.id, k.id);
    expect(b.kecamatan, k.kecamatan);
    expect(b.lat, k.lat);
    expect(b.lng, k.lng);
    expect(b.elevasiM, 87);
    expect(b.utcOffset, 7);
  });
}
