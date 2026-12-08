import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:camera/camera.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:gal/gal.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/kecamatan_model.dart';
import '../services/lokasi_pilihan_service.dart';
import '../services/tema_service.dart';
import '../services/kamera_rukyat_service.dart';
import '../services/lokasi_cache_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_button.dart';
import '../widgets/location_picker_sheet.dart';

/// Warna mode malam (red-light) -- dipilih merah tua supaya tidak
/// membuyarkan adaptasi gelap mata pengamat, konvensi umum astronomi
/// lapangan (observatorium, pelaut, dll.)
const _merahMalam = Color(0xFFFF3B30);

/// Layar "Kamera Rukyat" -- live view kamera dengan overlay AR posisi
/// hilal terhitung (azimut, tinggi, elongasi, umur bulan), garis ufuk,
/// waterpass digital, kontrol exposure/fokus manual, mode malam
/// (red-light), dan mode monokrom.
///
/// **PENTING (baca sebelum uji coba di device sungguhan):** overlay AR
/// ini bergantung pada sensor kompas (arah) DAN accelerometer (kemiringan
/// & kemiringan-samping/roll) perangkat. Rumus-rumus sensor
/// (`KameraRukyatService.pitchDariAccelerometer`/`rollDariAccelerometer`)
/// belum pernah diuji di perangkat fisik -- karena itu ada kontrol
/// "Kalibrasi" di layar ini: kalau marker hilal terasa meleset/terbalik
/// arah naik-turunnya, geser slider kalibrasi sampai cocok dengan
/// pengamatan Anda sendiri (mis. arahkan kamera ke Matahari yang jelas
/// terlihat, cocokkan marker Matahari -- bukan hilal -- ke posisi
/// sebenarnya, baru percaya pada marker hilal).
///
/// Kontrol Exposure Compensation & Focus Lock memakai API resmi paket
/// `camera` (`setExposureOffset`/`setFocusMode`) -- TIDAK termasuk
/// kontrol ISO/Shutter Speed mentah (paket ini tidak menyediakan akses
/// itu; butuh akses Camera2 API native langsung, di luar cakupan
/// implementasi saat ini).
class KameraRukyatScreen extends StatefulWidget {
  const KameraRukyatScreen({super.key});

  @override
  State<KameraRukyatScreen> createState() => _KameraRukyatScreenState();
}

class _KameraRukyatScreenState extends State<KameraRukyatScreen> with WidgetsBindingObserver {
  CameraController? _cameraController;
  String? _errorKamera;

  // Dipakai untuk "screenshot" gabungan kamera+overlay+data (fitur "foto
  // dengan data") -- membungkus SEMUA tampilan visual KECUALI tombol
  // kontrol bawah, supaya tombol tidak ikut kefoto.
  final GlobalKey _repaintKey = GlobalKey();

  StreamSubscription<CompassEvent>? _compassSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  // Arah dari flutter_compass -- hanya cadangan kalau magnetometer tidak
  // tersedia (lihat KameraRukyatService.azimutKamera).
  double _headingKompas = 0;
  double _magX = 0, _magY = 0, _magZ = 0;
  bool _adaMagnetometer = false;
  double? _azimutTerakhir;
  DeviceOrientation? _orientasiTerkunci;
  double _akurasiKompas = -1; // derajat, -1 = tidak diketahui
  // Accelerometer (sudah dihaluskan low-pass) -- pitch/roll dihitung di
  // getter supaya roll bisa mengikuti orientasi tampilan (potret/lanskap).
  double _accX = 0, _accY = 9.81, _accZ = 0;
  bool _lanskap = false;
  bool _panelTerbuka = false;
  double _kalibrasiOffset = 0; // derajat, dikoreksi manual oleh pengguna
  bool _sensorTersedia = true;

  KecamatanModel? _lokasi;
  Timer? _timerJam;
  DateTime _sekarangUtc = DateTime.now().toUtc();

  // --- Kontrol kamera manual ---
  double _exposureOffset = 0;
  double _minExposure = 0;
  double _maxExposure = 0;
  bool _fokusTerkunci = false;
  // Mode tampilan kamera diingat (8 Des 2026: semua pengaturan tersimpan).
  bool _modeGrayscale = TemaService.instance.baca<bool>('kamera_grayscale', false);
  bool _modeMalam = TemaService.instance.baca<bool>('kamera_malam', false);

  // --- Haptic saat target terkunci ---
  DateTime? _terakhirGetar;

  double get _pitchMentahDerajat => KameraRukyatService.pitchDariAccelerometer(_accX, _accY, _accZ);
  double get _rollDerajat => KameraRukyatService.rollDariAccelerometer(_accX, _accY, _accZ, lanskap: _lanskap);
  double get _pitchTerkoreksi => _pitchMentahDerajat + _kalibrasiOffset;

  /// Azimut bidik kamera: dari accelerometer+magnetometer kalau ada;
  /// saat kamera hampir tegak lurus ke zenit (azimut tak terdefinisi)
  /// pakai nilai terakhir; cadangan terakhir flutter_compass.
  double get _headingDerajat {
    if (_adaMagnetometer) {
      final az = KameraRukyatService.azimutKamera(_accX, _accY, _accZ, _magX, _magY, _magZ);
      if (az != null) {
        _azimutTerakhir = az;
        return az;
      }
      if (_azimutTerakhir != null) return _azimutTerakhir!;
    }
    return _headingKompas;
  }

  /// Kunci orientasi preview kamera mengikuti tampilan. Tanpa ini, saat HP
  /// dibidikkan tinggi (hampir datar) sensor orientasi kamera bisa berganti
  /// sendiri sehingga gambar preview tampil miring 90° (laporan uji).
  /// Orientasi hanya diperbarui saat HP cukup tegak (bukan hampir datar).
  void _kunciOrientasiPreview() {
    final c = _cameraController;
    if (c == null || !c.value.isInitialized) return;
    DeviceOrientation? target;
    if (_lanskap) {
      if (_accX.abs() > 5) target = _accX > 0 ? DeviceOrientation.landscapeLeft : DeviceOrientation.landscapeRight;
    } else {
      target = DeviceOrientation.portraitUp;
    }
    if (target == null || target == _orientasiTerkunci) return;
    _orientasiTerkunci = target;
    c.lockCaptureOrientation(target).catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Layar HARUS tetap menyala selama sesi rukyat -- pengamatan bisa
    // berlangsung lama, dan layar mati di tengah pengamatan (mengikuti
    // pengaturan timeout HP biasa) sangat mengganggu. Dimatikan lagi di
    // dispose() begitu pengguna keluar dari layar ini, supaya tidak
    // menguras baterai HP di luar sesi rukyat.
    WakelockPlus.enable();
    _inisialisasiKamera();
    _dengarkanSensor();
    _lokasi = LokasiCacheService.instance.lokasiCache;
    _muatLokasiAwal();
    _timerJam = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sekarangUtc = DateTime.now().toUtc());
    });
  }

  Future<void> _inisialisasiKamera() async {
    try {
      final kameraTersedia = await availableCameras();
      if (kameraTersedia.isEmpty) {
        setState(() => _errorKamera = 'Tidak ada kamera terdeteksi pada perangkat ini.');
        return;
      }
      final belakang = kameraTersedia.firstWhere(
        (k) => k.lensDirection == CameraLensDirection.back,
        orElse: () => kameraTersedia.first,
      );
      final controller = CameraController(belakang, ResolutionPreset.medium, enableAudio: false);
      await controller.initialize();
      // Rentang exposure compensation didukung -- beberapa perangkat/
      // kamera tidak mendukung sama sekali (min==max==0), kontrol
      // di UI otomatis disembunyikan kalau begitu.
      double minExp = 0, maxExp = 0;
      try {
        minExp = await controller.getMinExposureOffset();
        maxExp = await controller.getMaxExposureOffset();
      } catch (_) {
        // Diamkan -- sebagian perangkat/implementasi kamera tidak
        // mendukung query rentang exposure ini; kontrol otomatis
        // tersembunyi karena min==max==0.
      }
      if (!mounted) return;
      setState(() {
        _cameraController = controller;
        _orientasiTerkunci = null;
        _minExposure = minExp;
        _maxExposure = maxExp;
      });
    } catch (e) {
      if (mounted) setState(() => _errorKamera = 'Gagal mengakses kamera: $e');
    }
  }

  void _dengarkanSensor() {
    try {
      if (FlutterCompass.events != null) {
        _compassSub = FlutterCompass.events!.listen((event) {
          if (mounted && event.heading != null) {
            setState(() {
              _headingKompas = KameraRukyatService.normalisasiArah(event.heading!);
              _akurasiKompas = event.accuracy ?? -1;
            });
          }
        }, onError: (_) { if (mounted) setState(() => _sensorTersedia = false); });
      } else {
        _sensorTersedia = false;
      }
      // Magnetometer: azimut bidik kamera dihitung sendiri (benar juga saat
      // HP mendongak tinggi/lanskap -- flutter_compass bisa terbalik 180°).
      _magSub = magnetometerEventStream().listen((event) {
        if (!mounted) return;
        const a = 0.2;
        setState(() {
          if (!_adaMagnetometer) {
            _magX = event.x; _magY = event.y; _magZ = event.z;
            _adaMagnetometer = true;
          } else {
            _magX += a * (event.x - _magX);
            _magY += a * (event.y - _magY);
            _magZ += a * (event.z - _magZ);
          }
        });
      }, onError: (_) { if (mounted) setState(() => _adaMagnetometer = false); });
      _accelSub = accelerometerEventStream().listen((event) {
        if (!mounted) return;
        // Low-pass sederhana supaya angka & marker tidak bergetar.
        const a = 0.2;
        setState(() {
          _accX += a * (event.x - _accX);
          _accY += a * (event.y - _accY);
          _accZ += a * (event.z - _accZ);
        });
        _kunciOrientasiPreview();
      }, onError: (_) { if (mounted) setState(() => _sensorTersedia = false); });
    } catch (_) {
      setState(() => _sensorTersedia = false);
    }
  }

  /// Lokasi pengamatan pilihan terakhir (tersimpan); kalau tidak ada, GPS.
  Future<void> _muatLokasiAwal() async {
    final tersimpan = await LokasiPilihanService.instance.ambil(LokasiPilihanService.menuKamera);
    if (tersimpan == null) return _muatLokasi();
    if (mounted) setState(() => _lokasi = tersimpan);
  }

  Future<void> _muatLokasi({bool paksaRefresh = false}) async {
    final lokasi = await LokasiCacheService.instance.ambilLokasi(paksaRefresh: paksaRefresh);
    if (mounted && lokasi != null) setState(() => _lokasi = lokasi);
  }

  Future<void> _gantiLokasi() async {
    final terpilih = await LocationPickerSheet.show(context, judul: 'Pilih Lokasi Pengamatan');
    if (terpilih == kPilihGpsSentinel) {
      await LokasiPilihanService.instance.hapus(LokasiPilihanService.menuKamera);
      await _muatLokasi(paksaRefresh: true);
    } else if (terpilih is KecamatanModel) {
      LokasiCacheService.instance.simpan(terpilih);
      await LokasiPilihanService.instance.simpan(LokasiPilihanService.menuKamera, terpilih);
      setState(() => _lokasi = terpilih);
    }
  }

  /// Tanya dulu ke pengguna: foto polos atau ikut sertakan data lokasi &
  /// hisab yang tampil di layar (panel info, HUD, marker hilal/matahari).
  Future<void> _jepret() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    final pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.grey.shade900,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Simpan foto sebagai', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined, color: Colors.white),
              title: const Text('Hanya gambar', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Foto polos dari kamera, tanpa overlay apa pun', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
              onTap: () => Navigator.of(context).pop('polos'),
            ),
            ListTile(
              leading: const Icon(Icons.layers_outlined, color: Colors.white),
              title: const Text('Dengan data lokasi & hisab', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Termasuk marker hilal/matahari, koordinat, dan panel data yang tampil di layar', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
              onTap: () => Navigator.of(context).pop('data'),
            ),
          ],
        ),
      ),
    );

    if (pilihan == 'polos') {
      await _jepretPolos(controller);
    } else if (pilihan == 'data') {
      await _jepretDenganData();
    }
  }

  /// Foto polos langsung dari sensor kamera (perilaku asli, sebelum fitur
  /// "dengan data" ditambahkan) -- tidak ada overlay Flutter yang ikut
  /// termuat, murni citra kamera.
  Future<void> _jepretPolos(CameraController controller) async {
    try {
      final file = await controller.takePicture();
      // PENTING (perbaikan bug nyata dilaporkan pengguna): sebelumnya foto
      // disimpan ke getApplicationDocumentsDirectory() -- folder PRIVAT
      // milik aplikasi yang TIDAK PERNAH terlihat di Galeri HP sama sekali,
      // meski pesan "Foto tersimpan" tetap muncul (jadi terkesan berhasil
      // padahal pengguna tidak akan pernah menemukannya). Sekarang pakai
      // `gal`, yang menyimpan ke galeri PUBLIK sungguhan (album terpisah
      // "Aplikasi Falak" supaya gampang ditemukan, tidak campur dengan
      // foto kamera biasa).
      await Gal.putImage(file.path, album: 'Falak MA-LBY');
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto tersimpan ke galeri (album "Falak MA-LBY")')),
        );
      }
    } on GalException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan foto: ${e.type.message}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan foto: $e')));
      }
    }
  }

  /// Foto "screenshot" dari tampilan Flutter itu sendiri (kamera + overlay
  /// hilal/matahari + HUD + panel data) lewat RepaintBoundary yang
  /// membungkus Stack utama -- BUKAN dari sensor kamera langsung.
  ///
  /// CATATAN JUJUR soal batasan: karena ini screenshot tampilan (bukan
  /// capture sensor), resolusinya mengikuti resolusi LAYAR perangkat
  /// (biasanya lebih rendah dari resolusi sensor kamera sungguhan), dan
  /// preview kamera Flutter kadang punya rasio aspek yang sedikit berbeda
  /// dari citra sensor penuh -- wajar untuk teknik ini, bukan bug.
  Future<void> _jepretDenganData() async {
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Tampilan belum siap untuk difoto, coba lagi sesaat lagi.');
      }
      // pixelRatio 3.0 -- kompromi resolusi cukup tajam untuk disimpan/
      // dibagikan tanpa file jadi terlalu besar.
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Gagal mengonversi gambar.');

      await Gal.putImageBytes(byteData.buffer.asUint8List(), album: 'Falak MA-LBY', name: 'rukyat_data_${DateTime.now().millisecondsSinceEpoch}');
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto (dengan data) tersimpan ke galeri (album "Falak MA-LBY")')),
        );
      }
    } on GalException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan foto: ${e.type.message}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan foto: $e')));
      }
    }
  }

  Future<void> _toggleFokusKunci() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    final baru = !_fokusTerkunci;
    try {
      await controller.setFocusMode(baru ? FocusMode.locked : FocusMode.auto);
      setState(() => _fokusTerkunci = baru);
      HapticFeedback.selectionClick();
    } catch (_) {
      // Diamkan -- sebagian perangkat/implementasi kamera tidak
      // mendukung kunci fokus manual; tombol tetap ada tapi tidak
      // berefek pada perangkat itu.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perangkat ini tidak mendukung kunci fokus manual.')),
        );
      }
    }
  }

  Future<void> _ubahExposure(double nilai) async {
    setState(() => _exposureOffset = nilai);
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setExposureOffset(nilai);
    } catch (_) {
      // Diamkan -- sebagian perangkat tidak mendukung, slider tetap
      // ada tapi tidak berefek nyata pada gambar di perangkat itu.
    }
  }

  /// Getaran haptic singkat saat target (Hilal) TEPAT di tengah
  /// crosshair -- dengan jeda 2 detik antar getaran supaya tidak
  /// bergetar terus-menerus selama target tetap terkunci.
  void _cekTargetTerkunci((double, double)? posisiHilal) {
    if (posisiHilal == null || _lokasi == null) return;
    final (selAz, selTinggi) = KameraRukyatService.selisihArahKeTarget(
      azimutTarget: posisiHilal.$1, tinggiTarget: posisiHilal.$2,
      headingKamera: _headingDerajat, pitchKamera: _pitchTerkoreksi,
    );
    const ambangKunci = 1.5; // derajat
    final terkunci = selAz.abs() < ambangKunci && selTinggi.abs() < ambangKunci;
    if (!terkunci) return;
    final sekarang = DateTime.now();
    if (_terakhirGetar == null || sekarang.difference(_terakhirGetar!) > const Duration(seconds: 2)) {
      _terakhirGetar = sekarang;
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      // PENTING (perbaikan crash nyata FLUTTER-3 dari Sentry): setelah
      // dispose(), _cameraController WAJIB di-null-kan + setState() supaya
      // build() (dipicu timer jam yang tetap berjalan) jatuh ke tampilan
      // loading, bukan mencoba CameraPreview(_cameraController!) dengan
      // controller yang sudah dibuang -- itulah penyebab
      // "buildPreview() was called on a disposed CameraController".
      controller.dispose();
      if (mounted) setState(() => _cameraController = null);
    } else if (state == AppLifecycleState.resumed) {
      _inisialisasiKamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _cameraController?.dispose();
    _compassSub?.cancel();
    _accelSub?.cancel();
    _magSub?.cancel();
    _timerJam?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warnaAksen = _modeMalam ? _merahMalam : AppColors.emerald;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: Colors.black87,
        foregroundColor: _modeMalam ? _merahMalam : Colors.white,
        title: Text('Kamera Rukyat', style: TextStyle(color: _modeMalam ? _merahMalam : Colors.white)),
        iconTheme: IconThemeData(color: _modeMalam ? _merahMalam : Colors.white),
        actions: [
          IconButton(
            tooltip: _modeMalam ? 'Matikan mode malam' : 'Mode malam (red-light)',
            icon: Icon(_modeMalam ? Icons.nightlight_round : Icons.nightlight_outlined, color: warnaAksen),
            onPressed: () {
              setState(() => _modeMalam = !_modeMalam);
              TemaService.instance.simpan('kamera_malam', _modeMalam);
            },
          ),
          HomeButton(),
        ],
      ),
      body: SafeArea(
        child: _errorKamera != null
            ? _tampilanError()
            : _cameraController == null || !_cameraController!.value.isInitialized
                ? Center(child: CircularProgressIndicator(color: warnaAksen))
                : _tampilanKamera(warnaAksen),
      ),
    );
  }

  Widget _tampilanError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 48),
            const SizedBox(height: 12),
            Text(_errorKamera!, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _tampilanKamera(Color warnaAksen) {
    final lokasi = _lokasi;
    (double, double)? posisiHilal;
    (double, double)? posisiMatahari;
    double? elongasi;
    double? umurBulanJam;
    DateTime? ghurubMatahari;
    DateTime? ghurubBulan;
    double? lagMenit;
    if (lokasi != null) {
      posisiHilal = KameraRukyatService.posisiBulanSaatIni(utc: _sekarangUtc, lat: lokasi.lat, lng: lokasi.lng);
      posisiMatahari = KameraRukyatService.posisiMatahariSaatIni(utc: _sekarangUtc, lat: lokasi.lat, lng: lokasi.lng);
      elongasi = KameraRukyatService.elongasiSaatIni(utc: _sekarangUtc);
      umurBulanJam = KameraRukyatService.umurBulanJam(utc: _sekarangUtc);
      ghurubMatahari = KameraRukyatService.ghurubMatahari(tanggalUtc: _sekarangUtc, lat: lokasi.lat, lng: lokasi.lng);
      ghurubBulan = KameraRukyatService.ghurubBulan(tanggalUtc: _sekarangUtc, lat: lokasi.lat, lng: lokasi.lng);
      lagMenit = KameraRukyatService.lagMenit(tanggalUtc: _sekarangUtc, lat: lokasi.lat, lng: lokasi.lng);
      _cekTargetTerkunci(posisiHilal);
    }

    Widget preview = CameraPreview(_cameraController!);
    if (_modeGrayscale) {
      preview = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: preview,
      );
    }
    if (_modeMalam) {
      // Overlay merah transparan di atas preview -- bukan mengubah warna
      // asli citra (supaya hasil FOTO tetap warna asli), cuma tampilan
      // layar saat live-view demi menjaga adaptasi gelap mata pengamat.
      preview = Stack(fit: StackFit.expand, children: [
        preview,
        Container(color: _merahMalam.withOpacity(0.18)),
      ]);
    }

    return LayoutBuilder(builder: (context, ukuran) {
      // Tata letak menyesuaikan orientasi: potret -> kontrol di bawah;
      // lanskap -> kontrol jadi kolom di kanan, panel info di kiri-bawah
      // dengan lebar terbatas, supaya bidang pandang kamera tidak tertutup
      // (laporan uji 7 Des 2026: di lanskap panel menutup hampir seluruh
      // layar dan menimpa baris koordinat & jam).
      final lanskap = ukuran.maxWidth > ukuran.maxHeight;
      _lanskap = lanskap;
      // FOV kamera belakang tipikal ~60 x 45 derajat pada sisi panjang x
      // pendek sensor; di potret sisi panjang menjadi vertikal.
      final fovH = lanskap ? 60.0 : 45.0;
      final fovV = lanskap ? 45.0 : 60.0;
      final lebarPanel = lanskap ? min(380.0, ukuran.maxWidth * 0.48) : ukuran.maxWidth - 20;
      final tinggiMaksPanel = lanskap ? ukuran.maxHeight - 62 : ukuran.maxHeight * 0.42;
      const lebarKolomKontrol = 84.0;

      return Stack(
        fit: StackFit.expand,
        children: [
          // Dibungkus RepaintBoundary -- membolehkan tampilan ini (kamera +
          // overlay hilal/matahari + HUD + panel data) di-"screenshot"
          // sebagai satu gambar untuk fitur "foto dengan data". Kontrol
          // SENGAJA di luar boundary ini, supaya tombol tidak ikut termuat.
          RepaintBoundary(
            key: _repaintKey,
            child: Stack(
              fit: StackFit.expand,
              children: [
                preview,
                CustomPaint(
                  size: Size(ukuran.maxWidth, ukuran.maxHeight),
                  painter: _OverlayPainter(
                    headingDerajat: _headingDerajat,
                    pitchDerajat: _pitchTerkoreksi,
                    posisiHilal: posisiHilal,
                    posisiMatahari: posisiMatahari,
                    warnaAksen: warnaAksen,
                    modeMalam: _modeMalam,
                    fovHorizontal: fovH,
                    fovVertikal: fovV,
                    // Panah penunjuk arah dijaga di luar HUD atas & area
                    // kontrol, supaya tidak tertimpa.
                    tepiAman: lanskap
                        ? const EdgeInsets.fromLTRB(36, 58, lebarKolomKontrol + 20, 36)
                        : const EdgeInsets.fromLTRB(36, 58, 36, 110),
                  ),
                ),
                // --- HUD atas: koordinat, arah & tinggi bidik, jam ---
                Positioned(
                  left: 10, right: lanskap ? lebarKolomKontrol + 6 : 10, top: 6,
                  child: _hudAtas(lokasi, warnaAksen),
                ),
                if (!_sensorTersedia)
                  Positioned(
                    top: 46, left: 0, right: lanskap ? lebarKolomKontrol : 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.red.shade900.withOpacity(0.85), borderRadius: BorderRadius.circular(8)),
                        child: const Text('Sensor kompas/kemiringan tidak tersedia -- overlay tidak akurat', style: TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ),
                  )
                else if (_akurasiKompas >= 0 && _akurasiKompas > 15)
                  // Ambang "15" mengasumsikan accuracy dalam derajat (lihat
                  // catatan di flutter_compass); hanya teks bantuan.
                  Positioned(
                    top: 46, left: 0, right: lanskap ? lebarKolomKontrol : 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.orange.shade900.withOpacity(0.85), borderRadius: BorderRadius.circular(8)),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.explore_off_outlined, color: Colors.white, size: 14),
                            SizedBox(width: 6),
                            Flexible(child: Text('Kompas kurang akurat -- gerakkan HP pola angka 8', style: TextStyle(color: Colors.white, fontSize: 10.5))),
                          ],
                        ),
                      ),
                    ),
                  ),
                // --- Waterpass digital (kiri atas, di bawah HUD) ---
                Positioned(
                  left: 10, top: 48,
                  child: _waterpass(warnaAksen),
                ),
                Positioned(
                  left: 10,
                  bottom: lanskap ? 8 : 92,
                  width: lebarPanel,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: tinggiMaksPanel),
                    child: _panelInfo(lokasi, posisiHilal, posisiMatahari, elongasi, umurBulanJam, ghurubMatahari, ghurubBulan, lagMenit, warnaAksen),
                  ),
                ),
              ],
            ),
          ),
          // --- Kontrol (thumb-zone) ---
          if (lanskap)
            Positioned(
              right: 6, top: 6, bottom: 6, width: lebarKolomKontrol - 10,
              child: _kontrol(warnaAksen, vertikal: true),
            )
          else
            Positioned(
              left: 10, right: 10, bottom: 8,
              child: _kontrol(warnaAksen, vertikal: false),
            ),
        ],
      );
    });
  }

  Widget _hudAtas(KecamatanModel? lokasi, Color warnaAksen) {
    final lokal = _sekarangUtc.toLocal();
    final jamStr = '${lokal.hour.toString().padLeft(2, '0')}:'
        '${lokal.minute.toString().padLeft(2, '0')}:'
        '${lokal.second.toString().padLeft(2, '0')}';
    final warnaTeks = _modeMalam ? _merahMalam : Colors.white;
    final warnaRedup = _modeMalam ? _merahMalam : Colors.white70;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.55), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(Icons.gps_fixed, size: 13, color: lokasi != null ? warnaAksen : Colors.grey),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              lokasi != null ? '${lokasi.lat.toStringAsFixed(4)}, ${lokasi.lng.toStringAsFixed(4)}' : 'Lokasi belum tersedia',
              style: TextStyle(color: warnaTeks, fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Arah (azimut) bidikan kamera',
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.explore_outlined, size: 13, color: warnaRedup),
              const SizedBox(width: 3),
              Text('${_headingDerajat.toStringAsFixed(0)}°', style: TextStyle(color: warnaRedup, fontSize: 11)),
            ]),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Tinggi bidikan kamera dari ufuk',
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.height, size: 13, color: warnaRedup),
              const SizedBox(width: 2),
              Text('${_pitchTerkoreksi.toStringAsFixed(0)}°', style: TextStyle(color: warnaRedup, fontSize: 11)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(jamStr, style: TextStyle(color: warnaTeks, fontSize: 11, fontWeight: FontWeight.bold, fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }

  /// Indikator waterpass digital sederhana -- lingkaran dengan titik yang
  /// bergeser sesuai pitch (atas-bawah) & roll (kiri-kanan) perangkat.
  /// Titik hijau/merah di tengah lingkaran = HP benar-benar rata.
  Widget _waterpass(Color warnaAksen) {
    const ukuran = 56.0;
    const batasDerajat = 20.0; // rentang tampilan penuh lingkaran
    final dx = (_rollDerajat / batasDerajat).clamp(-1.0, 1.0) * (ukuran / 2 - 8);
    final dy = (_pitchTerkoreksi / batasDerajat).clamp(-1.0, 1.0) * (ukuran / 2 - 8);
    final rata = _rollDerajat.abs() < 1.5 && _pitchTerkoreksi.abs() < 1.5;
    return Container(
      width: ukuran, height: ukuran,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        shape: BoxShape.circle,
        border: Border.all(color: (rata ? Colors.greenAccent : Colors.white24), width: 1.5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: 1, height: ukuran, color: Colors.white24),
          Container(width: ukuran, height: 1, color: Colors.white24),
          Transform.translate(
            offset: Offset(dx, dy),
            child: Container(
              width: 10, height: 10,
              decoration: BoxDecoration(
                color: rata ? Colors.greenAccent : Colors.redAccent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelInfo(
    KecamatanModel? lokasi,
    (double, double)? posisiHilal,
    (double, double)? posisiMatahari,
    double? elongasi,
    double? umurBulanJam,
    DateTime? ghurubMatahari,
    DateTime? ghurubBulan,
    double? lagMenit,
    Color warnaAksen,
  ) {
    String fmtJamWib(DateTime? utc) {
      if (utc == null) return '--:--';
      final wib = utc.add(const Duration(hours: 7));
      return '${wib.hour.toString().padLeft(2, '0')}:${wib.minute.toString().padLeft(2, '0')} WIB';
    }

    String fmtUmur(double jam) {
      if (jam < 0) return 'belum ijtimak (ijtimak ~${(-jam).toStringAsFixed(1)} jam lagi)';
      return 'umur ${jam.toStringAsFixed(1)} jam';
    }

    final warnaTeks = _modeMalam ? _merahMalam : Colors.white;
    final warnaRedup = _modeMalam ? _merahMalam.withOpacity(0.8) : Colors.grey.shade300;
    final warnaHilal = _modeMalam ? _merahMalam : Colors.greenAccent;
    final warnaMatahari = _modeMalam ? _merahMalam : Colors.orange.shade200;
    final warnaTombol = _modeMalam ? _merahMalam : Colors.greenAccent;

    Widget baris(String label, String isi, Color warna, {bool tebal = false}) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 62, child: Text(label, style: TextStyle(color: warna, fontSize: 11, fontWeight: FontWeight.w700))),
              Expanded(child: Text(isi, style: TextStyle(color: warna, fontSize: 11, fontWeight: tebal ? FontWeight.w600 : FontWeight.normal))),
            ],
          ),
        );

    final ringkas = <Widget>[
      if (posisiHilal != null) ...[
        baris('Hilal', 'Az ${posisiHilal.$1.toStringAsFixed(1)}°  •  Tinggi ${posisiHilal.$2.toStringAsFixed(1)}°'
            '${elongasi != null ? '  •  Elong ${elongasi.toStringAsFixed(1)}°' : ''}', warnaHilal, tebal: true),
        if (umurBulanJam != null) baris('', fmtUmur(umurBulanJam), warnaHilal),
      ],
      if (posisiMatahari != null)
        baris('Matahari', 'Az ${posisiMatahari.$1.toStringAsFixed(1)}°  •  Tinggi ${posisiMatahari.$2.toStringAsFixed(1)}°', warnaMatahari),
    ];

    final detail = <Widget>[
      const SizedBox(height: 6),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.location_on_outlined, size: 14, color: warnaRedup),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lokasi?.kecamatan ?? 'Lokasi belum tersedia',
                  style: TextStyle(color: warnaTeks, fontSize: 11.5, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (lokasi != null) ...[
                  Text(
                    [lokasi.kabupaten, lokasi.provinsi].where((e) => e != null).join(', '),
                    style: TextStyle(color: warnaRedup, fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${lokasi.lat.toStringAsFixed(4)}, ${lokasi.lng.toStringAsFixed(4)}'
                    '${lokasi.elevasiM != null ? '  •  ${lokasi.elevasiM} mdpl' : ''}',
                    style: TextStyle(color: warnaRedup, fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: _gantiLokasi,
            style: OutlinedButton.styleFrom(
              foregroundColor: warnaTombol,
              side: BorderSide(color: warnaTombol.withOpacity(0.7)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Ganti', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      if (ghurubMatahari != null || ghurubBulan != null)
        baris('Ghurub', 'Matahari ${fmtJamWib(ghurubMatahari)}  •  Bulan ${fmtJamWib(ghurubBulan)}'
            '${lagMenit != null ? '  •  Lag ${lagMenit.toStringAsFixed(0)} mnt' : ''}', warnaRedup),
      baris('Kamera', 'Arah ${_headingDerajat.toStringAsFixed(0)}°  •  Tinggi bidik ${_pitchTerkoreksi.toStringAsFixed(0)}°', warnaRedup),
      Row(
        children: [
          SizedBox(width: 62, child: Text('Kalibrasi', style: TextStyle(color: warnaRedup, fontSize: 10.5))),
          Expanded(
            child: Slider(
              value: _kalibrasiOffset,
              min: -30, max: 30,
              activeColor: warnaAksen,
              onChanged: (v) => setState(() => _kalibrasiOffset = v),
            ),
          ),
          SizedBox(width: 34, child: Text('${_kalibrasiOffset.toStringAsFixed(0)}°', textAlign: TextAlign.end, style: TextStyle(color: warnaRedup, fontSize: 10.5))),
        ],
      ),
      if (_maxExposure > _minExposure)
        Row(
          children: [
            SizedBox(width: 62, child: Text('Exposure', style: TextStyle(color: warnaRedup, fontSize: 10.5))),
            Expanded(
              child: Slider(
                value: _exposureOffset.clamp(_minExposure, _maxExposure),
                min: _minExposure, max: _maxExposure,
                activeColor: warnaAksen,
                onChanged: _ubahExposure,
              ),
            ),
            SizedBox(width: 34, child: Text(_exposureOffset.toStringAsFixed(1), textAlign: TextAlign.end, style: TextStyle(color: warnaRedup, fontSize: 10.5))),
          ],
        ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.62), borderRadius: BorderRadius.circular(12)),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Panel bisa diciutkan supaya bidang pandang kamera lega.
            InkWell(
              onTap: () => setState(() => _panelTerbuka = !_panelTerbuka),
              child: Row(
                children: [
                  Expanded(child: Text(_panelTerbuka ? 'Data hisab & pengaturan' : 'Data hisab', style: TextStyle(color: warnaRedup, fontSize: 10.5, fontWeight: FontWeight.w600))),
                  Text(_panelTerbuka ? 'Ringkas' : 'Detail & kalibrasi', style: TextStyle(color: warnaTombol, fontSize: 10.5)),
                  Icon(_panelTerbuka ? Icons.expand_more : Icons.expand_less, size: 18, color: warnaTombol),
                ],
              ),
            ),
            ...ringkas,
            if (_panelTerbuka) ...detail,
          ],
        ),
      ),
    );
  }

  /// Tombol kontrol (thumb-zone): baris di bawah layar saat potret, kolom
  /// di sisi kanan saat lanskap.
  Widget _kontrol(Color warnaAksen, {required bool vertikal}) {
    Widget tombolBulat({required IconData icon, required VoidCallback onTap, bool aktif = false, String? tooltip}) {
      return Tooltip(
        message: tooltip ?? '',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: aktif ? warnaAksen.withOpacity(0.9) : Colors.black.withOpacity(0.55),
              shape: BoxShape.circle,
              border: Border.all(color: aktif ? warnaAksen : Colors.white24, width: 1.5),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      );
    }

    final tombol = <Widget>[
      tombolBulat(
        icon: _modeGrayscale ? Icons.filter_b_and_w : Icons.filter_b_and_w_outlined,
        aktif: _modeGrayscale,
        tooltip: 'Mode Monokrom',
        onTap: () {
          setState(() => _modeGrayscale = !_modeGrayscale);
          TemaService.instance.simpan('kamera_grayscale', _modeGrayscale);
        },
      ),
      tombolBulat(
        icon: _fokusTerkunci ? Icons.center_focus_strong : Icons.center_focus_weak_outlined,
        aktif: _fokusTerkunci,
        tooltip: 'Kunci Fokus',
        onTap: _toggleFokusKunci,
      ),
      InkWell(
        onTap: _jepret,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          width: 64, height: 64,
          decoration: BoxDecoration(
            color: warnaAksen,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
        ),
      ),
      tombolBulat(
        icon: Icons.refresh_rounded,
        tooltip: 'Segarkan Lokasi',
        onTap: () => _muatLokasi(paksaRefresh: true),
      ),
      tombolBulat(
        icon: Icons.wb_iridescent_outlined,
        tooltip: 'Reset Exposure',
        onTap: () => _ubahExposure(0),
      ),
    ];

    if (vertikal) {
      return Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: tombol);
    }
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: tombol);
  }
}

class _OverlayPainter extends CustomPainter {
  final double headingDerajat;
  final double pitchDerajat;
  final (double, double)? posisiHilal;
  final (double, double)? posisiMatahari;
  final Color warnaAksen;
  final bool modeMalam;
  final double fovHorizontal;
  final double fovVertikal;

  /// Jarak minimum panah penunjuk dari tepi layar (menghindari HUD atas &
  /// area tombol).
  final EdgeInsets tepiAman;

  _OverlayPainter({
    required this.headingDerajat, required this.pitchDerajat,
    this.posisiHilal, this.posisiMatahari,
    required this.warnaAksen, required this.modeMalam,
    this.fovHorizontal = 60, this.fovVertikal = 45,
    this.tepiAman = const EdgeInsets.all(36),
  });

  /// Kotak label yang sudah digambar pada frame ini -- label berikutnya
  /// digeser kalau bertabrakan (laporan uji: label "Matahari" & "Hilal"
  /// saling menimpa).
  final List<Rect> _labelTerpakai = [];

  @override
  void paint(Canvas canvas, Size size) {
    _labelTerpakai.clear();
    final warnaCrosshair = modeMalam ? _merahMalam.withOpacity(0.7) : Colors.white.withOpacity(0.6);
    final paintCrosshair = Paint()..color = warnaCrosshair..strokeWidth = 1;
    final pusat = Offset(size.width / 2, size.height / 2);
    canvas.drawLine(pusat.translate(-14, 0), pusat.translate(14, 0), paintCrosshair);
    canvas.drawLine(pusat.translate(0, -14), pusat.translate(0, 14), paintCrosshair);
    canvas.drawCircle(pusat, 30, Paint()..color = warnaCrosshair..style = PaintingStyle.stroke..strokeWidth = 1);

    // Garis ufuk (tinggi 0) -- proyeksi tan sama dengan marker.
    if (pitchDerajat.abs() < fovVertikal / 2) {
      final fracHorizon = tan(-pitchDerajat * pi / 180) / tan(fovVertikal / 2 * pi / 180);
      final yHorizon = size.height / 2 - fracHorizon * (size.height / 2);
      canvas.drawLine(
        Offset(0, yHorizon), Offset(size.width, yHorizon),
        Paint()..color = (modeMalam ? _merahMalam : Colors.cyanAccent).withOpacity(0.5)..strokeWidth = 1.5,
      );
    }

    final warnaMatahari = modeMalam ? _merahMalam : Colors.orange;
    final warnaHilal = modeMalam ? _merahMalam : Colors.greenAccent;

    void gambarTarget((double, double)? posisi, Color warna, String label) {
      if (posisi == null) return;
      final (az, tinggi) = posisi;
      final p = KameraRukyatService.proyeksiKeLayar(
        azimutTarget: az, tinggiTarget: tinggi,
        headingKamera: headingDerajat, pitchKamera: pitchDerajat,
        lebarLayar: size.width, tinggiLayar: size.height,
        fovHorizontalDerajat: fovHorizontal, fovVertikalDerajat: fovVertikal,
      );
      if (p != null) {
        _gambarMarker(canvas, size, Offset(p.$1, p.$2), warna, label);
      } else {
        final (selAz, selTinggi) = KameraRukyatService.selisihArahKeTarget(
          azimutTarget: az, tinggiTarget: tinggi,
          headingKamera: headingDerajat, pitchKamera: pitchDerajat,
        );
        _gambarPanahTepi(canvas, size, selAz, selTinggi, warna, label);
      }
    }

    gambarTarget(posisiMatahari, warnaMatahari, 'Matahari');
    gambarTarget(posisiHilal, warnaHilal, 'Hilal');
  }

  /// Gambar label di [posisi] (pojok kiri atas); kalau menimpa label lain,
  /// geser ke bawah/atas sampai bebas.
  void _gambarLabel(Canvas canvas, Size size, TextPainter tp, Offset posisi) {
    var kotak = posisi & tp.size;
    kotak = kotak.shift(Offset(
      (kotak.left < 4 ? 4 - kotak.left : 0) + (kotak.right > size.width - 4 ? size.width - 4 - kotak.right : 0),
      (kotak.top < 4 ? 4 - kotak.top : 0) + (kotak.bottom > size.height - 4 ? size.height - 4 - kotak.bottom : 0),
    ));
    var percobaan = 0;
    while (_labelTerpakai.any((r) => r.overlaps(kotak.inflate(2))) && percobaan < 6) {
      final arah = kotak.center.dy > size.height / 2 ? -1.0 : 1.0;
      kotak = kotak.shift(Offset(0, arah * (tp.height + 4)));
      percobaan++;
    }
    _labelTerpakai.add(kotak);
    canvas.drawRRect(
      RRect.fromRectAndRadius(kotak.inflate(3), const Radius.circular(4)),
      Paint()..color = Colors.black.withOpacity(0.45),
    );
    tp.paint(canvas, kotak.topLeft);
  }

  /// Panah di tepi layar menunjuk ke arah target yang berada di LUAR
  /// bidang pandang kamera -- diproyeksikan ke tepi kotak aman (di dalam
  /// [tepiAman]) supaya tidak tertimpa HUD atau tombol.
  void _gambarPanahTepi(Canvas canvas, Size size, double selisihAzimut, double selisihTinggi, Color warna, String label) {
    final area = tepiAman.deflateRect(Offset.zero & size);
    final pusat = area.center;
    // Sumbu Y layar terbalik dari "tinggi" (naik = nilai Y makin kecil).
    final arahX = selisihAzimut;
    final arahY = -selisihTinggi;
    if (arahX == 0 && arahY == 0) return;

    final batasX = area.width / 2;
    final batasY = area.height / 2;
    final tX = arahX == 0 ? double.infinity : (batasX / arahX.abs());
    final tY = arahY == 0 ? double.infinity : (batasY / arahY.abs());
    final t = tX < tY ? tX : tY;
    final titikTepi = pusat.translate(arahX * t, arahY * t);

    final sudutRotasi = atan2(arahY, arahX);
    final jarakDerajat = sqrt(selisihAzimut * selisihAzimut + selisihTinggi * selisihTinggi);

    canvas.save();
    canvas.translate(titikTepi.dx, titikTepi.dy);
    canvas.rotate(sudutRotasi);
    final path = Path()
      ..moveTo(14, 0)
      ..lineTo(-8, -9)
      ..lineTo(-8, 9)
      ..close();
    canvas.drawPath(path, Paint()..color = warna.withOpacity(0.9));
    canvas.restore();

    final tp = TextPainter(
      text: TextSpan(
        text: '$label  ${jarakDerajat.toStringAsFixed(0)}°',
        style: TextStyle(color: warna, fontSize: 10.5, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    // Label sedikit ke arah pusat layar dari ujung panah.
    final arahPanjang = sqrt(arahX * arahX + arahY * arahY);
    final posisi = titikTepi.translate(-arahX / arahPanjang * 30 - tp.width / 2, -arahY / arahPanjang * 30 - tp.height / 2);
    _gambarLabel(canvas, size, tp, posisi);
  }

  void _gambarMarker(Canvas canvas, Size size, Offset pos, Color warna, String label) {
    canvas.drawCircle(pos, 18, Paint()..color = warna.withOpacity(0.15));
    canvas.drawCircle(pos, 18, Paint()..color = warna..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawLine(pos.translate(-24, 0), pos.translate(-18, 0), Paint()..color = warna..strokeWidth = 2);
    canvas.drawLine(pos.translate(18, 0), pos.translate(24, 0), Paint()..color = warna..strokeWidth = 2);
    canvas.drawLine(pos.translate(0, -24), pos.translate(0, -18), Paint()..color = warna..strokeWidth = 2);
    canvas.drawLine(pos.translate(0, 18), pos.translate(0, 24), Paint()..color = warna..strokeWidth = 2);

    final tp = TextPainter(
      text: TextSpan(text: label, style: TextStyle(color: warna, fontSize: 11, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    _gambarLabel(canvas, size, tp, pos.translate(-tp.width / 2, 26));
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter oldDelegate) =>
      oldDelegate.headingDerajat != headingDerajat ||
      oldDelegate.pitchDerajat != pitchDerajat ||
      oldDelegate.posisiHilal != posisiHilal ||
      oldDelegate.posisiMatahari != posisiMatahari ||
      oldDelegate.modeMalam != modeMalam ||
      oldDelegate.fovHorizontal != fovHorizontal ||
      oldDelegate.fovVertikal != fovVertikal ||
      oldDelegate.tepiAman != tepiAman;
}
