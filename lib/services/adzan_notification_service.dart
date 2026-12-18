import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import '../models/kecamatan_model.dart';
import '../services/hisab_service.dart';
import 'lokasi_cache_service.dart';
import 'prayer_settings_service.dart';

/// Pilihan "volume" notifikasi adzan.
///
/// CATATAN JUJUR: Android/iOS TIDAK mengizinkan aplikasi mengatur volume
/// kontinu (0-100%) untuk suara notifikasi -- itu wewenang penggeser volume
/// sistem di HP. Yang BISA diatur aplikasi hanyalah KE MANA notifikasi itu
/// merujuk: [normal] ikut volume "Notifikasi" HP, [keras] ikut volume
/// "Alarm" HP (biasanya lebih keras & bisa menembus mode senyap/Do Not
/// Disturb -- makanya lebih cocok untuk adzan).
enum VolumeAdzan { normal, keras }

/// Bunyi pemberitahuan per waktu (18 Des 2026, permintaan alfin: bawaan
/// cukup suara pengumuman pendek seperti "Waktunya sholat Dzuhur").
/// - [pengumuman]: kalimat pendek; rekaman android_adzan/pengumuman_<waktu>.mp3
///   bila ada, selain itu mesin suara bahasa Indonesia bawaan HP (TTS).
/// - [adzan]: rekaman adzan penuh (pilihan suara adzan).
/// - [nada]: nada notifikasi bawaan HP.
/// - [mati]: tidak ada pemberitahuan untuk waktu itu.
enum ModeBunyi { pengumuman, adzan, nada, mati }

/// Satu waktu yang bisa diberi pemberitahuan.
class WaktuPemberitahuan {
  /// Nama seperti dari HisabService.hitung ('Dhuhur', "Isya'").
  final String kunci;
  /// Nama tampilan.
  final String nama;
  /// Kalimat pengumuman (ejaan untuk mesin suara).
  final String ucapan;
  /// Nama file rekaman pengumuman (res/raw), bila kelak tersedia.
  final String rekaman;
  final bool fardhu;
  final ModeBunyi bawaan;
  const WaktuPemberitahuan(this.kunci, this.nama, this.ucapan, this.rekaman,
      {this.fardhu = false, this.bawaan = ModeBunyi.pengumuman});
}

class AdzanNotificationService {
  AdzanNotificationService._internal();
  static final AdzanNotificationService instance = AdzanNotificationService._internal();

  static const _boxName = 'adzan_settings';
  static const _keyAktif = 'aktif';
  static const _keyVolume = 'volume';
  static const _keySuara = 'suara';
  static const _keySuaraSubuh = 'suara_subuh';

  /// Suara adzan bawaan aplikasi (res/raw/adzan_N.mp3, kiriman alfin
  /// 14 Des 2026). Indeks 0 = nada notifikasi bawaan HP.
  static const daftarSuara = <String>[
    'Nada bawaan HP',
    'Adzan 1 (3:16)',
    'Adzan 2 (2:37)',
    'Adzan 3 (2:17)',
    'Adzan 4 (3:57)',
    'Adzan Subuh (4:16)',
  ];

  static const _keyIqomah = 'iqomah_aktif';
  static const _keyIqomahMenit = 'iqomah_menit';

  /// Pengingat iqomah (suara res/raw/iqomah.mp3) [menit] setelah adzan.
  Future<bool> isIqomahAktif() async => (await _box()).get(_keyIqomah, defaultValue: false) as bool;
  Future<int> getIqomahMenit() async => (await _box()).get(_keyIqomahMenit, defaultValue: 10) as int;
  Future<void> setIqomah({bool? aktif, int? menit}) async {
    final box = await _box();
    if (aktif != null) await box.put(_keyIqomah, aktif);
    if (menit != null) await box.put(_keyIqomahMenit, menit);
  }

  Future<NotificationDetails> _detailIqomah() async {
    final keras = await getVolume() == VolumeAdzan.keras;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'iqomah_${keras ? 'keras' : 'normal'}',
        'Iqomah (${keras ? 'Keras' : 'Normal'})',
        channelDescription: 'Pengingat iqomah setelah adzan',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('iqomah'),
        enableVibration: true,
        audioAttributesUsage: keras ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: const DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
    );
  }

  Future<void> dengarkanIqomah() async {
    if (kIsWeb) return;
    if (_android) {
      await _putarNative('Contoh suara iqomah', 'Ketuk Hentikan untuk menghentikan suara.', 'iqomah');
      return;
    }
    await initialize();
    await _plugin.show(96, 'Contoh suara iqomah', 'Geser notifikasi ini untuk menghentikan.', await _detailIqomah());
  }

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Android: adzan & iqomah diputar PEMUTAR NATIVE (AdzanService,
  /// MediaPlayer + AlarmManager), bukan suara notifikasi (15 Des 2026,
  /// laporan alfin: hanya 1 dari 5 adzan berbunyi + kresek di awal).
  /// iOS tetap memakai notifikasi.
  static const _kanal = MethodChannel('falak/adzan');
  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String _namaSuara(int suara) => suara > 0 ? 'adzan_$suara' : '';

  Future<void> _putarNative(String judul, String teks, String suara) async {
    final keras = await getVolume() == VolumeAdzan.keras;
    try {
      await _kanal.invokeMethod('putar', {'judul': judul, 'teks': teks, 'suara': suara, 'keras': keras});
    } catch (_) {}
  }

  /// Hentikan suara adzan/iqomah yang sedang diputar (Android).
  Future<void> hentikanSuara() async {
    if (!_android) return;
    try {
      await _kanal.invokeMethod('berhenti');
    } catch (_) {}
  }

  /// 8 waktu, urutan = indeks id jadwal. Catatan: dulu daftar ini memakai
  /// 'Dzuhur' padahal HisabService menamainya 'Dhuhur', sehingga
  /// pemberitahuan Dzuhur tidak pernah terjadwal (diperbaiki 18 Des 2026).
  static const daftarWaktu = <WaktuPemberitahuan>[
    WaktuPemberitahuan('Imsak', 'Imsak', 'Waktu imsak telah tiba', 'pengumuman_imsak', bawaan: ModeBunyi.mati),
    WaktuPemberitahuan('Subuh', 'Subuh', 'Waktunya sholat Subuh', 'pengumuman_subuh', fardhu: true),
    WaktuPemberitahuan('Terbit', 'Terbit', 'Matahari telah terbit', 'pengumuman_terbit'),
    WaktuPemberitahuan('Dhuha', 'Dhuha', 'Masuk waktu Dhuha', 'pengumuman_dhuha'),
    WaktuPemberitahuan('Dhuhur', 'Dzuhur', 'Waktunya sholat Dzuhur', 'pengumuman_dzuhur', fardhu: true),
    WaktuPemberitahuan('Ashar', 'Ashar', 'Waktunya sholat Ashar', 'pengumuman_ashar', fardhu: true),
    WaktuPemberitahuan('Maghrib', 'Maghrib', 'Waktunya sholat Maghrib', 'pengumuman_maghrib', fardhu: true),
    WaktuPemberitahuan("Isya'", "Isya'", 'Waktunya sholat Isya', 'pengumuman_isya', fardhu: true),
  ];

  static String _kunciMode(WaktuPemberitahuan w) => 'mode_${w.rekaman.substring(11)}';

  Future<ModeBunyi> getMode(WaktuPemberitahuan w) async {
    final i = (await _box()).get(_kunciMode(w), defaultValue: w.bawaan.index) as int;
    return (i >= 0 && i < ModeBunyi.values.length) ? ModeBunyi.values[i] : w.bawaan;
  }

  Future<void> setMode(WaktuPemberitahuan w, ModeBunyi m) async => (await _box()).put(_kunciMode(w), m.index);

  /// Putar contoh pengumuman satu waktu (Android).
  Future<void> dengarkanPengumuman(WaktuPemberitahuan w) async {
    if (!_android) return;
    final keras = await getVolume() == VolumeAdzan.keras;
    try {
      await _kanal.invokeMethod('putar', {
        'judul': 'Contoh pengumuman ${w.nama}',
        'teks': '${w.ucapan}. Ketuk Hentikan untuk menghentikan.',
        'suara': w.rekaman,
        'keras': keras,
        'ucapan': w.ucapan,
      });
    } catch (_) {}
  }

  Future<Box> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox(_boxName);
    return Hive.box(_boxName);
  }

  Future<bool> isAktif() async {
    final box = await _box();
    return box.get(_keyAktif, defaultValue: false) as bool;
  }

  Future<VolumeAdzan> getVolume() async {
    final box = await _box();
    final idx = box.get(_keyVolume, defaultValue: 0) as int;
    return VolumeAdzan.values[idx];
  }

  Future<void> setVolume(VolumeAdzan v) async {
    final box = await _box();
    await box.put(_keyVolume, v.index);
  }

  Future<int> getSuara({bool subuh = false}) async {
    final box = await _box();
    final umum = box.get(_keySuara, defaultValue: 1) as int;
    // Bawaan Subuh = rekaman adzan Subuh (indeks 5, keterangan alfin 14 Des 2026).
    final v = subuh ? box.get(_keySuaraSubuh, defaultValue: 5) as int : umum;
    return (v >= 0 && v < daftarSuara.length) ? v : 1;
  }

  Future<void> setSuara(int i, {bool subuh = false}) async {
    final box = await _box();
    await box.put(subuh ? _keySuaraSubuh : _keySuara, i);
  }

  /// Putar contoh suara lewat notifikasi langsung (geser notifikasi untuk
  /// menghentikan suara).
  Future<void> dengarkan(int suara) async {
    if (kIsWeb) return;
    if (_android) {
      await _putarNative('Contoh suara adzan', '${daftarSuara[suara]} -- ketuk Hentikan untuk menghentikan.',
          _namaSuara(suara));
      return;
    }
    await initialize();
    await _plugin.show(97, 'Contoh suara adzan', '${daftarSuara[suara]} -- geser notifikasi ini untuk menghentikan.',
        _detailUntuk(suara, await getVolume()));
  }

  /// Inisialisasi plugin. Dipanggil sekali saat aplikasi mulai -- TIDAK
  /// menyalakan notifikasi apa pun dengan sendirinya.
  Future<void> initialize() async {
    // PENTING (Seer/Sentry FLUTTER-5, FLUTTER-6): flutter_local_notifications
    // TIDAK didesain untuk web -- lihat catatan lengkap di
    // jadwalkanUntukHariIni() di bawah. Dipanggil TANPA SYARAT dari
    // main.dart setiap startup, jadi penjagaan di sini paling mendasar --
    // tanpa ini seluruh method lain di bawah yang memanggil initialize()
    // dulu (aktifkan, jadwalkanUntukHariIni) tetap berisiko di web.
    if (kIsWeb) return;
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );
    _initialized = true;
  }

  /// Mengaktifkan notifikasi adzan (default OFF sebelum ini dipanggil).
  /// Meminta izin notifikasi eksplisit ke pengguna di sini (bukan otomatis
  /// saat app dibuka), sesuai permintaan "default mati, minta izin/aktif
  /// hanya kalau pengguna nyalakan sendiri".
  Future<bool> aktifkan() async {
    // Notifikasi adzan (proses latar belakang terjadwal) memang tidak
    // relevan/didukung di web -- lihat catatan di jadwalkanUntukHariIni().
    if (kIsWeb) return false;
    await initialize();

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidPlugin?.requestNotificationsPermission() ?? true;
    // Alarm tepat waktu (Android 12+): tanpa ini notifikasi bisa telat.
    if (androidPlugin != null && !(await androidPlugin.canScheduleExactNotifications() ?? true)) {
      await androidPlugin.requestExactAlarmsPermission();
    }

    final iosPlugin = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final grantedIos = await iosPlugin?.requestPermissions(alert: true, badge: true, sound: true) ?? true;

    if (granted && grantedIos) {
      final box = await _box();
      await box.put(_keyAktif, true);
      await jadwalkanUlang();
      return true;
    }
    return false;
  }

  Future<void> matikan() async {
    final box = await _box();
    await box.put(_keyAktif, false);
    if (kIsWeb) return;
    await _batalkanAdzan();
  }

  Future<void> _batalkanAdzan() async {
    if (_android) {
      try {
        await _kanal.invokeMethod('batal');
      } catch (_) {}
    }
    try {
      final tertunda = await _plugin.pendingNotificationRequests();
      for (final p in tertunda) {
        if (p.id < 1000000000) await _plugin.cancel(p.id);
      }
    } catch (_) {
      for (var i = 0; i < daftarWaktu.length; i++) {
        await _plugin.cancel(100 + i);
      }
    }
  }

  /// Lokasi terakhir yang dipakai menjadwalkan (untuk jadwal ulang saat
  /// pengaturan diubah tanpa menunggu Beranda dihitung ulang).
  KecamatanModel? _lokasiTerakhir;

  /// Izin alarm tepat waktu (Android 12+). Bila belum ada, notifikasi tetap
  /// dijadwalkan tetapi bisa terlambat beberapa menit.
  Future<bool> bolehAlarmTepat() async {
    if (kIsWeb) return false;
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? true;
  }

  /// Notifikasi uji: langsung muncul sekarang, dan satu lagi 1 menit lagi
  /// lewat jadwal (menguji jalur yang sama dengan adzan).
  Future<String> uji() async {
    if (kIsWeb) return 'Tidak tersedia di web.';
    await initialize();
    final detail = await _detail();
    await _plugin.show(99, 'Uji notifikasi adzan', 'Notifikasi langsung berhasil tampil.', detail);
    final tepat = await bolehAlarmTepat();
    if (_android) {
      // Jalur yang sama persis dengan adzan: alarm -> pemutar native.
      try {
        final suara = await getSuara();
        final dzuhur = daftarWaktu[4];
        final pengumuman = await getMode(dzuhur) == ModeBunyi.pengumuman;
        await _kanal.invokeMethod('jadwalkan', {
          'json': jsonEncode([
            {
              'id': 98,
              'waktu': DateTime.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch,
              'judul': 'Uji adzan (terjadwal)',
              'teks': 'Pemberitahuan terjadwal 1 menit berhasil. Ketuk Hentikan untuk menghentikan.',
              'suara': pengumuman ? dzuhur.rekaman : _namaSuara(suara),
              'keras': await getVolume() == VolumeAdzan.keras,
              if (pengumuman) 'ucapan': dzuhur.ucapan,
            }
          ]),
          'ganti': false,
        });
      } catch (e) {
        return 'Notifikasi langsung dikirim, tetapi penjadwalan adzan gagal: $e';
      }
      return tepat
          ? 'Notifikasi uji dikirim. Suara uji akan berbunyi 1 menit lagi.'
          : 'Notifikasi uji dikirim. Suara uji akan berbunyi sekitar 1 menit lagi '
              '(izin "Alarm & pengingat" belum aktif, jadi bisa terlambat).';
    }
    try {
      await _plugin.zonedSchedule(
        98,
        'Uji notifikasi adzan (terjadwal)',
        'Notifikasi terjadwal 1 menit berhasil.',
        tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
        detail,
        androidScheduleMode: tepat ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      return 'Notifikasi langsung dikirim, tetapi penjadwalan gagal: $e';
    }
    return tepat
        ? 'Notifikasi uji dikirim. Satu notifikasi lagi akan muncul 1 menit lagi.'
        : 'Notifikasi uji dikirim. Notifikasi terjadwal akan muncul sekitar 1 menit lagi '
            '(izin "Alarm & pengingat" belum aktif, jadi bisa terlambat).';
  }

  Future<NotificationDetails> _detail({bool subuh = false}) async =>
      _detailUntuk(await getSuara(subuh: subuh), await getVolume());

  /// Saluran (channel) Android dibedakan per suara & volume, karena suara
  /// sebuah channel tidak bisa diubah setelah dibuat. Suara notifikasi
  /// diputar sampai habis (atau sampai notifikasi digeser/diketuk).
  NotificationDetails _detailUntuk(int suara, VolumeAdzan volume) {
    final keras = volume == VolumeAdzan.keras;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'adzan_s${suara}_${volume.name}',
        'Adzan: ${daftarSuara[suara]} (${keras ? 'Keras' : 'Normal'})',
        channelDescription: 'Notifikasi pengingat waktu shalat',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: suara > 0 ? RawResourceAndroidNotificationSound('adzan_$suara') : null,
        enableVibration: true,
        audioAttributesUsage: keras ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: const DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
    );
  }

  /// Hapus channel lama (sebelum ada pilihan suara) agar tidak menumpuk
  /// di pengaturan notifikasi HP.
  Future<void> _hapusChannelLama() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final id in ['adzan_channel_normal', 'adzan_channel_keras']) {
      try {
        await android?.deleteNotificationChannel(id);
      } catch (_) {}
    }
  }

  /// Jadwalkan pemberitahuan 8 waktu (mode per waktu, lihat [ModeBunyi]) untuk [jumlahHari] hari ke depan
  /// (10 Des 2026: laporan alfin "notifikasi adzan tidak berfungsi").
  ///
  /// Perbaikan dibanding versi lama:
  /// - dulu hanya HARI INI; bila aplikasi tidak dibuka besoknya, tidak ada
  ///   notifikasi. Sekarang 7 hari ke depan (35 notifikasi), dan dijadwalkan
  ///   ulang setiap Beranda dihitung / pengaturan diubah;
  /// - dulu selalu mode "exact": di Android 12+ tanpa izin Alarm tepat
  ///   waktu, penjadwalan GAGAL total (exception). Sekarang memakai mode
  ///   tepat bila diizinkan, selain itu mode tidak-tepat (tetap muncul).
  Future<void> jadwalkanBeberapaHari(KecamatanModel lokasi, {int jumlahHari = 7}) async {
    if (kIsWeb) return;
    _lokasiTerakhir = lokasi;
    if (lokasi.utcOffset == null) return;
    if (!await isAktif()) return;
    await initialize();
    await _batalkanAdzan();

    final pengaturan = PrayerSettingsService();
    final ihtiyath = await pengaturan.getIhtiyath();
    final sudutIsya = await pengaturan.getSudutIsya();
    final sudutSubuh = await pengaturan.getSudutSubuh();
    await _hapusChannelLama();
    final detail = await _detail();
    final detailSubuh = await _detail(subuh: true);
    final iqomahAktif = await isIqomahAktif();
    final iqomahMenit = await getIqomahMenit();
    final detailIqomah = iqomahAktif ? await _detailIqomah() : null;
    final tepat = await bolehAlarmTepat();
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final keras = await getVolume() == VolumeAdzan.keras;
    final suaraUmum = _namaSuara(await getSuara());
    final suaraSubuh = _namaSuara(await getSuara(subuh: true));
    final mode = [for (final w in daftarWaktu) await getMode(w)];
    final detailNada = _detailUntuk(0, await getVolume());
    final jadwalNative = <Map<String, Object>>[];

    for (var d = 0; d < jumlahHari; d++) {
      final entries = HisabService.hitung(
        tanggal: hariIni.add(Duration(days: d)),
        lat: lokasi.lat,
        lng: lokasi.lng,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        utcOffset: lokasi.utcOffset!,
        sudutIsya: sudutIsya,
        sudutSubuh: sudutSubuh,
        ihtiyathMenit: ihtiyath,
      );
      for (final entry in entries) {
        final iw = daftarWaktu.indexWhere((w) => w.kunci == entry.nama);
        if (iw < 0) continue;
        final w = daftarWaktu[iw];
        final m = mode[iw];
        if (m == ModeBunyi.mati) continue;
        // Waktu daerah lokasi -> instan UTC (tidak bergantung zona HP).
        final utc = DateTime.utc(entry.waktuDaerah.year, entry.waktuDaerah.month, entry.waktuDaerah.day,
                entry.waktuDaerah.hour, entry.waktuDaerah.minute, entry.waktuDaerah.second)
            .subtract(Duration(hours: lokasi.utcOffset!));
        if (!utc.isAfter(now.toUtc())) continue;
        final id = 100 + d * 10 + iw; // 100..169, tetap di bawah id kegiatan
        final jam = '${_dua(entry.waktuDaerah.hour)}:${_dua(entry.waktuDaerah.minute)} ${lokasi.zonaWaktu ?? ''}'.trim();
        final teksAdzan = w.fardhu
            ? 'Telah masuk waktu shalat ${w.nama} ($jam) untuk ${lokasi.kecamatan}.'
            : '${w.ucapan} ($jam) di ${lokasi.kecamatan}.';
        final suara = switch (m) {
          ModeBunyi.pengumuman => w.rekaman,
          ModeBunyi.adzan => w.fardhu ? (iw == 1 ? suaraSubuh : suaraUmum) : '',
          _ => '',
        };
        final iqomahIni = iqomahAktif && w.fardhu;
        if (_android) {
          // id unik per hari & waktu -> requestCode PendingIntent unik.
          jadwalNative.add({
            'id': id,
            'waktu': utc.millisecondsSinceEpoch,
            'judul': 'Waktu ${w.nama}',
            'teks': teksAdzan,
            'suara': suara,
            'keras': keras,
            if (m == ModeBunyi.pengumuman) 'ucapan': w.ucapan,
          });
          if (iqomahIni) {
            jadwalNative.add({
              'id': 200 + d * 10 + iw,
              'waktu': utc.add(Duration(minutes: iqomahMenit)).millisecondsSinceEpoch,
              'judul': 'Iqomah ${w.nama}',
              'teks': 'Iqomah shalat ${w.nama} ($iqomahMenit menit setelah adzan).',
              'suara': 'iqomah',
              'keras': keras,
            });
          }
          continue;
        }
        try {
          await _plugin.zonedSchedule(
            id,
            'Waktu ${w.nama}',
            teksAdzan,
            tz.TZDateTime.from(utc, tz.local),
            m == ModeBunyi.adzan && w.fardhu ? (iw == 1 ? detailSubuh : detail) : detailNada,
            androidScheduleMode:
                tepat ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (_) {
          // Satu jadwal gagal tidak boleh menggagalkan semuanya.
        }
        if (detailIqomah != null && iqomahIni) {
          try {
            await _plugin.zonedSchedule(
              200 + d * 10 + iw, // 200..269
              'Iqomah ${w.nama}',
              'Iqomah shalat ${w.nama} ($iqomahMenit menit setelah adzan).',
              tz.TZDateTime.from(utc.add(Duration(minutes: iqomahMenit)), tz.local),
              detailIqomah,
              androidScheduleMode:
                  tepat ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            );
          } catch (_) {}
        }
      }
    }
    if (_android) {
      try {
        await _kanal.invokeMethod('jadwalkan', {'json': jsonEncode(jadwalNative), 'ganti': true});
      } catch (_) {}
    }
  }

  static String _dua(int n) => n.toString().padLeft(2, '0');

  /// Jadwal ulang memakai lokasi terakhir (mis. setelah volume diubah atau
  /// notifikasi baru diaktifkan).
  Future<void> jadwalkanUlang() async {
    final l = _lokasiTerakhir ?? LokasiCacheService.instance.lokasiBeranda.value;
    if (l != null) await jadwalkanBeberapaHari(l);
  }
}
