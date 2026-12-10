import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'adzan_notification_service.dart';
import 'foto_kegiatan.dart';

/// Catatan kegiatan per tanggal + pengingat (alarm). Permintaan alfin
/// 8 Des 2026: "catatan kegiatan tiap tgl perharinya.. kasih alarm".
class Kegiatan {
  final String id;
  final DateTime tanggal; // tanggal saja (jam diabaikan)
  final String judul;
  final String catatan;

  /// Jam pengingat dalam menit sejak 00:00 (null = tanpa pengingat).
  final int? menitPengingat;

  /// Asal kegiatan, mis. "wafat:<id catatan wafat>" untuk pengingat yang
  /// dibuat otomatis dari Hitungan Wafat. Kosong = dibuat manual.
  final String sumber;

  /// Jam acara dalam menit sejak 00:00 (null = tidak diisi), terpisah dari
  /// jam alarm; dan lokasi acara (permintaan alfin 10 Des 2026).
  final int? menitAcara;
  final String lokasi;

  /// Foto lampiran (undangan, dll.): path file di folder aplikasi
  /// "kegiatan_foto/" (permintaan alfin 10 Des 2026).
  final List<String> foto;

  const Kegiatan({
    required this.id,
    required this.tanggal,
    required this.judul,
    this.catatan = '',
    this.menitPengingat,
    this.sumber = '',
    this.menitAcara,
    this.lokasi = '',
    this.foto = const [],
  });

  /// Isi notifikasi: "Jam 19:30 • Masjid Al-Falah • catatan".
  String get isiNotifikasi {
    final bagian = <String>[
      if (menitAcara != null) 'Jam ${KegiatanService.labelMenit(menitAcara!)}',
      if (lokasi.isNotEmpty) lokasi,
      if (catatan.isNotEmpty) catatan,
    ];
    return bagian.isEmpty ? 'Pengingat kegiatan hari ini' : bagian.join(' \u2022 ');
  }

  DateTime? get waktuPengingat => menitPengingat == null
      ? null
      : DateTime(tanggal.year, tanggal.month, tanggal.day, menitPengingat! ~/ 60, menitPengingat! % 60);

  String get kunciTanggal => KegiatanService.kunci(tanggal);

  Map<String, dynamic> toJson() => {
        'id': id,
        'tanggal': kunciTanggal,
        'judul': judul,
        'catatan': catatan,
        'menit': menitPengingat,
        'sumber': sumber,
        if (menitAcara != null) 'menit_acara': menitAcara,
        if (lokasi.isNotEmpty) 'lokasi': lokasi,
        if (foto.isNotEmpty) 'foto': foto,
      };

  factory Kegiatan.fromJson(Map<String, dynamic> j) {
    final p = (j['tanggal'] as String).split('-').map(int.parse).toList();
    return Kegiatan(
      id: j['id'] as String,
      tanggal: DateTime(p[0], p[1], p[2]),
      judul: (j['judul'] as String?) ?? '',
      catatan: (j['catatan'] as String?) ?? '',
      menitPengingat: j['menit'] as int?,
      sumber: (j['sumber'] as String?) ?? '',
      menitAcara: j['menit_acara'] as int?,
      lokasi: (j['lokasi'] as String?) ?? '',
      foto: ((j['foto'] as List?) ?? const []).whereType<String>().toList(),
    );
  }
}

class KegiatanService {
  KegiatanService._();
  static final instance = KegiatanService._();

  static const _boxName = 'kegiatan';

  /// ID notifikasi kegiatan ada di rentang 1.000.000.000 ke atas, terpisah
  /// dari notifikasi adzan (di bawahnya).
  static const idNotifAwal = 1000000000;

  static String labelMenit(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  static String kunci(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Hash FNV-1a 32-bit (stabil antar-jalan, tidak seperti String.hashCode).
  static int idNotifikasi(String id) {
    var h = 0x811c9dc5;
    for (final c in utf8.encode(id)) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return idNotifAwal + h % 1000000000;
  }

  Future<Box<String>> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox<String>(_boxName);
    return Hive.box<String>(_boxName);
  }

  Future<List<Kegiatan>> semua() async {
    final box = await _box();
    final list = <Kegiatan>[];
    for (final v in box.values) {
      try {
        list.add(Kegiatan.fromJson(json.decode(v) as Map<String, dynamic>));
      } catch (_) {}
    }
    list.sort((a, b) {
      final c = a.tanggal.compareTo(b.tanggal);
      return c != 0 ? c : (a.menitPengingat ?? 0).compareTo(b.menitPengingat ?? 0);
    });
    return list;
  }

  Future<List<Kegiatan>> padaTanggal(DateTime t) async {
    final k = kunci(t);
    return (await semua()).where((e) => e.kunciTanggal == k).toList();
  }

  /// Kunci tanggal ("yyyy-mm-dd") yang punya kegiatan, untuk tanda di kalender.
  Future<Set<String>> tanggalBerkegiatan() async => (await semua()).map((e) => e.kunciTanggal).toSet();

  Future<void> simpan(Kegiatan k, {bool jadwalkan = true}) async {
    final box = await _box();
    await box.put(k.id, json.encode(k.toJson()));
    if (jadwalkan) await _jadwalkan(k);
  }

  Future<void> hapus(String id) async {
    final box = await _box();
    final raw = box.get(id);
    if (raw != null) {
      try {
        await FotoKegiatan.hapusSemua(Kegiatan.fromJson(json.decode(raw) as Map<String, dynamic>).foto);
      } catch (_) {}
    }
    await box.delete(id);
    await _batalkan(id);
  }

  /// Hapus semua kegiatan dari satu sumber (mis. pengingat satu almarhum).
  Future<void> hapusSumber(String sumber) async {
    for (final k in await semua()) {
      if (k.sumber == sumber) await hapus(k.id);
    }
  }

  // ---------------- Notifikasi ----------------

  FlutterLocalNotificationsPlugin get _plugin => FlutterLocalNotificationsPlugin();

  /// Minta izin notifikasi (Android 13+) dan alarm tepat waktu (Android 12+).
  /// Dipanggil saat pengguna pertama kali memasang pengingat.
  Future<bool> mintaIzin() async {
    if (kIsWeb) return false;
    await AdzanNotificationService.instance.initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final notif = await android?.requestNotificationsPermission() ?? true;
    if (android != null && !(await android.canScheduleExactNotifications() ?? true)) {
      await android.requestExactAlarmsPermission();
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final notifIos = await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? true;
    return notif && notifIos;
  }

  Future<void> _batalkan(String id) async {
    if (kIsWeb) return;
    try {
      await AdzanNotificationService.instance.initialize();
      await _plugin.cancel(idNotifikasi(id));
    } catch (_) {}
  }

  Future<void> _jadwalkan(Kegiatan k) async {
    if (kIsWeb) return;
    await _batalkan(k.id);
    final waktu = k.waktuPengingat;
    if (waktu == null || !waktu.isAfter(DateTime.now())) return;
    try {
      await AdzanNotificationService.instance.initialize();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final bolehTepat = await android?.canScheduleExactNotifications() ?? true;
      await _plugin.zonedSchedule(
        idNotifikasi(k.id),
        k.judul,
        k.isiNotifikasi,
        tz.TZDateTime.from(waktu, tz.local),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'pengingat_kegiatan',
            'Pengingat Kegiatan',
            channelDescription: 'Alarm pengingat catatan kegiatan di kalender',
            importance: Importance.max,
            priority: Priority.high,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            category: AndroidNotificationCategory.reminder,
            styleInformation: BigTextStyleInformation(k.isiNotifikasi),
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
        ),
        androidScheduleMode:
            bolehTepat ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // Penjadwalan gagal (izin ditolak, dll): catatan tetap tersimpan.
    }
  }

  /// Jadwalkan ulang semua pengingat yang akan datang. Dipanggil saat
  /// aplikasi mulai dan setelah memulihkan cadangan (data hasil Auto
  /// Backup/pulihkan belum punya jadwal notifikasi di HP baru).
  Future<void> jadwalkanSemua() async {
    if (kIsWeb) return;
    final now = DateTime.now();
    for (final k in await semua()) {
      final w = k.waktuPengingat;
      if (w != null && w.isAfter(now)) await _jadwalkan(k);
    }
  }
}
