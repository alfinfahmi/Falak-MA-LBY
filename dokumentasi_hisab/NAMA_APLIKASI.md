# Nama aplikasi: Falak MA-LBY

- Nama di layar HP: **Falak MA-LBY**
- Judul di Play Store / App Store: **Falak MA-LBY – Falak Ma'had Aly Lirboyo: Hisab, Shalat & Kiblat**

Diganti di: AndroidManifest (`android:label`, lewat workflow), Info.plist iOS
(`CFBundleDisplayName`/`CFBundleName`, langkah baru di workflow), web
(`<title>`, apple-mobile-web-app-title, manifest.json name/short_name),
`MaterialApp.title`, judul beranda, judul GitHub Release, teks backup titik
kustom, album galeri Kamera Rukyat, deskripsi pubspec.

SENGAJA TIDAK diubah: `name: pencari_kecamatan` di pubspec.yaml & `--org
com.lflirboyo` -> applicationId/bundle id tetap `com.lflirboyo.pencari_kecamatan`,
supaya APK baru bisa memperbarui aplikasi yg sudah terpasang dan import
`package:pencari_kecamatan/...` di test tidak rusak.

Catatan: foto Kamera Rukyat lama tetap di album "Aplikasi Falak"; foto baru
masuk album "Falak MA-LBY".
