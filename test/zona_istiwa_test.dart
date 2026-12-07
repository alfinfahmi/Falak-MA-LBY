import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/home_widget_sync_service.dart';

void main() {
  test('zona Istiwa Kediri (bujur 111,99) dengan EoT +8,5 menit', () {
    // 111,9929 x 4 = 447,97 menit; + 8,5 = 456,47 -> 456 = 07:36
    expect(HomeWidgetSyncService.zonaIstiwa(111.9929, 8.5), 'GMT+07:36');
  });
  test('bujur barat menghasilkan tanda minus', () {
    expect(HomeWidgetSyncService.zonaIstiwa(-74.0, 0), 'GMT-04:56');
  });
}
