# Tanda tangan APK tetap (Des 2026) — v1.0.20+21

Masalah: update lewat banner gagal, "App not installed as package conflicts
with an existing package". Penyebab: workflow tidak punya konfigurasi signing,
jadi APK release ditandatangani debug keystore runner GitHub yang acak di
setiap build.

Perbaikan: langkah workflow "Pasang keystore rilis TETAP" (sebelum langkah
lint) mendekode keystore dari GitHub Secrets ke `android/app/upload-keystore.jks`,
menulis `android/key.properties`, dan menambahkan `signingConfigs.release` di
`android/app/build.gradle(.kts)`. Diuji pada template `flutter create` asli
(Flutter 3.50.2). Detail & cara mengisi secret: `PANDUAN_GITHUB_ACTIONS.md`
bagian Keystore.

Satu kali: semua HP yang memasang versi lama harus uninstall dulu (data lokal
seperti favorit/pengaturan ikut terhapus), lalu pasang v1.0.20. Setelah itu
update berikutnya terpasang normal.

## Perbaikan build #114
Build gagal: `Unresolved reference 'util'` / `'io'` di `build.gradle.kts`
baris 38–39. Di dalam blok `android {}`, nama `java` merujuk ke ekstensi Gradle
`java`, bukan paket Java, sehingga `java.util.Properties` tidak dikenali.
Sekarang `import java.io.FileInputStream` dan `import java.util.Properties`
disisipkan di baris paling atas file, dan blok signing memakai `Properties()`
/ `FileInputStream(...)` (pola yang sama dengan panduan resmi Flutter).
Pesan "deprecated ... android {" hanyalah peringatan bawaan template Flutter
(AGP 9), bukan penyebab gagal.

Repo kini `alfinfahmi/Falak-MA-LBY`: `_namaRepo` di
`lib/services/update_checker_service.dart` diperbarui.
