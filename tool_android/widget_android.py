"""Membuat 4 widget Android AFLAK (layout XML, drawable, info XML, Kotlin,
Activity pengaturan widget, MainActivity, AndroidManifest).

Dijalankan di GitHub Actions setelah `flutter create` (folder android/ dibuat
ulang tiap build). Bisa juga dijalankan lokal dari akar repo:
    python3 tool_android/widget_android.py

15 Des 2026 (alfin setuju semua saran perapian):
1. 7 widget digabung menjadi 4:
   - Waktu Shalat         (dulu: Waktu Shalat Berikutnya + Jadwal Shalat)
   - Kalender & Hitung Mundur (dulu: Tanggal Hari Ini + Kalender & Hitung Mundur)
   - Jam                  (dulu: Jam WIB & Istiwa' + Jam Istiwa')
   - Kalender Bulan
   Widget menyesuaikan ukurannya: Waktu Shalat kecil = shalat berikutnya +
   hitung mundur, diperbesar = ditambah daftar jadwal; Kalender & Hitung
   Mundur pendek = tanggal saja.
2. Pengaturan per widget saat dipasang (dan "Atur ulang" di Android 12+):
   latar Terang/Gelap, transparansi, warna teks, (Jam: tampilan WIB/Istiwa',
   tanggal), lewat WidgetAturActivity.
3. Gaya seragam: sudut 18dp, jarak tepi 12dp, huruf sans-serif-medium,
   footer "Lajnah Falakiyah" di widget berlatar.
4. Pratinjau daftar widget = gambar PNG yang menyerupai tampilan asli
   (android_widget_preview/, dibuat tool_widget_preview/buat_pratinjau.py).

Catatan kode Kotlin: ditulis sebagai teks biasa (bukan f-string) dan token
@@NAMA@@ diganti warna; JANGAN menulis "${{" di file workflow.
"""
import pathlib
import re
import shutil

PKG = "com.lflirboyo.pencari_kecamatan"
PKG_PATH = "com/lflirboyo/pencari_kecamatan"
RES = pathlib.Path("android/app/src/main/res")
KOTLIN = pathlib.Path(f"android/app/src/main/kotlin/{PKG_PATH}")
for d in (KOTLIN, RES / "layout", RES / "xml", RES / "drawable", RES / "drawable-nodpi", RES / "raw"):
    d.mkdir(parents=True, exist_ok=True)

WARNA = {
    "HIJAU": "#0D5C3A", "MERAH": "#B3261E", "COKLAT": "#3B2A2A", "GELAP": "#1B1C1A",
    "ABU": "#6E6A64", "EMAS": "#D4AF37", "EMAS_TUA": "#8A6D00",
}
HIJAU, MERAH, COKLAT, GELAP, ABU, EMAS, EMAS_TUA = (WARNA[k] for k in
    ("HIJAU", "MERAH", "COKLAT", "GELAP", "ABU", "EMAS", "EMAS_TUA"))


def kt(teks: str) -> str:
    """Ganti token @@NAMA@@ dengan warna; selebihnya teks Kotlin apa adanya."""
    for k, v in WARNA.items():
        teks = teks.replace(f"@@{k}@@", v)
    return teks.replace("@@PKG@@", PKG)


def tulis(path: pathlib.Path, isi: str):
    path.write_text(isi.lstrip("\n"))


def sp(n):
    return f'android:textSize="{n}sp"'


HURUF = 'android:fontFamily="sans-serif-medium"'
HURUF_JAM = 'android:fontFamily="sans-serif-medium" android:letterSpacing="-0.02" android:includeFontPadding="false"'
BAYANGAN = 'android:shadowColor="#80000000" android:shadowDx="0" android:shadowDy="1" android:shadowRadius="4"'

# ======================= DRAWABLE =======================
SHAPE = '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="{isi}" />{garis}
    <corners android:radius="{r}dp" />
</shape>
'''


def shape(nama, isi, r=18, garis=None):
    g = f'\n    <stroke android:width="1dp" android:color="{garis}" />' if garis else ""
    tulis(RES / "drawable" / f"{nama}.xml", SHAPE.format(isi=isi, garis=g, r=r))


# Latar: t = terang (putih), g = gelap; angka = persen opak (100 = penuh).
for m, rgb, garis_rgb in (("t", "FFFFFF", "0D5C3A"), ("g", "1B1C1A", "FFFFFF")):
    for o in (25, 50, 75, 100):
        shape(f"widget_bg_{m}{o}", "#%02X%s" % (round(0xF7 * o / 100), rgb),
              garis="#%02X%s" % (round(0x55 * o / 100), garis_rgb))
shape("widget_bg_0", "#00000000")
shape("widget_bg", "#F7FFFFFF", garis="#550D5C3A")          # bawaan sebelum diatur
shape("widget_row_highlight", "#1F0D5C3A", r=8)
shape("widget_chip", "#4D8FBF7A", r=14)
# Ikon roda gigi (Material Icons "settings", lisensi Apache 2.0).
tulis(RES / "drawable" / "widget_ikon_atur.xml", '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF"
        android:pathData="M19.14,12.94c0.04,-0.3 0.06,-0.61 0.06,-0.94c0,-0.32 -0.02,-0.64 -0.07,-0.94l2.03,-1.58c0.18,-0.14 0.23,-0.41 0.12,-0.61l-1.92,-3.32c-0.12,-0.22 -0.37,-0.29 -0.59,-0.22l-2.39,0.96c-0.5,-0.38 -1.03,-0.7 -1.62,-0.94L14.4,2.81c-0.04,-0.24 -0.24,-0.41 -0.48,-0.41h-3.84c-0.24,0 -0.43,0.17 -0.47,0.41L9.25,5.35C8.66,5.59 8.12,5.92 7.63,6.29L5.24,5.33c-0.22,-0.08 -0.47,0 -0.59,0.22L2.74,8.87C2.62,9.08 2.66,9.34 2.86,9.48l2.03,1.58C4.84,11.36 4.8,11.69 4.8,12s0.02,0.64 0.07,0.94l-2.03,1.58c-0.18,0.14 -0.23,0.41 -0.12,0.61l1.92,3.32c0.12,0.22 0.37,0.29 0.59,0.22l2.39,-0.96c0.5,0.38 1.03,0.7 1.62,0.94l0.36,2.54c0.05,0.24 0.24,0.41 0.48,0.41h3.84c0.24,0 0.44,-0.17 0.47,-0.41l0.36,-2.54c0.59,-0.24 1.13,-0.56 1.62,-0.94l2.39,0.96c0.22,0.08 0.47,0 0.59,-0.22l1.92,-3.32c0.12,-0.22 0.07,-0.47 -0.12,-0.61L19.14,12.94zM12,15.6c-1.98,0 -3.6,-1.62 -3.6,-3.6s1.62,-3.6 3.6,-3.6s3.6,1.62 3.6,3.6S13.98,15.6 12,15.6z" />
</vector>
''')
shape("widget_row_highlight_g", "#33FFFFFF", r=8)
shape("widget_hari_ini", "#40D4AF37", r=7, garis="#FFD4AF37")
for nama, w in (("ahad", MERAH), ("jumat", HIJAU), ("biasa", COKLAT)):
    shape(f"widget_hari_{nama}", w, r=6)

# Gambar pratinjau daftar widget + suara adzan (res/raw, keep.xml).
for png in pathlib.Path("android_widget_preview").glob("*.png"):
    shutil.copy(png, RES / "drawable-nodpi" / png.name)
for mp3 in pathlib.Path("android_adzan").glob("*.mp3"):
    shutil.copy(mp3, RES / "raw" / mp3.name)
tulis(RES / "raw" / "keep.xml",
      '<?xml version="1.0" encoding="utf-8"?>\n'
      '<resources xmlns:tools="http://schemas.android.com/tools" '
      'tools:keep="@raw/adzan_*,@raw/iqomah,@raw/pengumuman_*" />\n')

FOOTER = f'''
    <TextView
        android:id="@+id/widget_footer"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="end"
        android:text="Lajnah Falakiyah"
        android:textColor="#8C0D5C3A"
        {sp(8)}
        android:textStyle="italic" />'''


def akar(id_root, isi, gravity=""):
    g = f'\n    android:gravity="{gravity}"' if gravity else ""
    return f'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/{id_root}"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"{g}
    android:background="@drawable/widget_bg_0"
    android:padding="12dp">{isi}
</LinearLayout>
'''


def tv(id_, size, warna=GELAP, lebar="wrap_content", tebal=False, extra="", teks="--"):
    t = '\n        android:textStyle="bold"' if tebal else ""
    return f'''
    <TextView
        android:id="@+id/{id_}"
        android:layout_width="{lebar}"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:ellipsize="end"
        android:text="{teks}"
        android:textColor="{warna}"
        {HURUF}
        {sp(size)}{t}{extra} />'''


# ======================= LAYOUT 1: Waktu Shalat (Jadwal Shalat) =======================
# 16 Des 2026: susunan mengikuti widget jadwal pada umumnya yang diminta alfin
# (acuan: Digital Falak) -- jam besar + zona di atas, judul + chip hitung
# mundur + tombol atur, lokasi, garis, lalu daftar jadwal satu kolom.
baris = ""
for i in range(8):
    baris += f'''
        <LinearLayout
            android:id="@+id/jadwal_row_{i}"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:orientation="horizontal"
            android:gravity="center_vertical"
            android:paddingTop="2dp"
            android:paddingBottom="2dp"
            android:paddingStart="10dp"
            android:paddingEnd="10dp">
            <TextView
                android:id="@+id/jadwal_nama_{i}"
                android:layout_width="0dp"
                android:layout_height="wrap_content"
                android:layout_weight="1"
                android:maxLines="1"
                android:includeFontPadding="false"
                android:text="--"
                android:textColor="{GELAP}"
                {sp(14)} />
            <TextView
                android:id="@+id/jadwal_jam_{i}"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:includeFontPadding="false"
                android:text="--:--"
                android:textColor="{GELAP}"
                android:textStyle="bold"
                {sp(14)} />
        </LinearLayout>'''

tulis(RES / "layout" / "widget_waktu.xml", akar("widget_waktu_root", f'''
    <TextClock
        android:id="@+id/waktu_jam_besar"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center"
        android:maxLines="1"
        android:format12Hour="HH:mm"
        android:format24Hour="HH:mm"
        android:textColor="{GELAP}"
        {HURUF_JAM}
        {sp(40)} />
    <TextView
        android:id="@+id/waktu_zona"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center"
        android:text="WIB"
        android:textColor="{ABU}"
        {sp(11)} />
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="6dp"
        android:orientation="horizontal"
        android:gravity="center_vertical">
        <ImageView
            android:id="@+id/waktu_logo"
            android:layout_width="22dp"
            android:layout_height="22dp"
            android:layout_marginEnd="8dp"
            android:src="@mipmap/ic_launcher" />
        <TextView
            android:id="@+id/waktu_judul_jadwal"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:maxLines="1"
            android:ellipsize="end"
            android:text="Jadwal Shalat"
            android:textColor="{GELAP}"
            android:textStyle="bold"
            {HURUF}
            {sp(16)} />
        <Chronometer
            android:id="@+id/waktu_hitung"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:background="@drawable/widget_chip"
            android:paddingStart="10dp"
            android:paddingEnd="10dp"
            android:paddingTop="3dp"
            android:paddingBottom="3dp"
            android:maxLines="1"
            android:textColor="{EMAS}"
            {HURUF}
            {sp(12)} />
        <ImageView
            android:id="@+id/waktu_atur"
            android:layout_width="30dp"
            android:layout_height="30dp"
            android:layout_marginStart="4dp"
            android:padding="5dp"
            android:src="@drawable/widget_ikon_atur" />
    </LinearLayout>{tv("waktu_lokasi", 11, ABU, "match_parent", extra=chr(10) + '        android:layout_marginTop="2dp"')}
    <FrameLayout
        android:id="@+id/waktu_garis"
        android:layout_width="match_parent"
        android:layout_height="1dp"
        android:layout_marginTop="6dp"
        android:layout_marginBottom="2dp"
        android:background="#33FFFFFF" />
    <LinearLayout
        android:id="@+id/jadwal_daftar"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:orientation="vertical">{baris}
    </LinearLayout>'''))

# ======================= LAYOUT 2: Kalender & Hitung Mundur =======================
tulis(RES / "layout" / "widget_hitung.xml", akar("widget_hitung_root", f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal"
        android:gravity="center">
        <TextView
            android:id="@+id/hitung_angka"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:text="--"
            android:textColor="{HIJAU}"
            {HURUF_JAM}
            {sp(54)} />
        <LinearLayout
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:layout_marginStart="12dp"
            android:orientation="vertical">{tv("hitung_hari", 18, GELAP, tebal=True)}{tv("hitung_masehi", 15, GELAP)}{tv("hitung_hijri", 15, HIJAU)}{tv("hitung_libur", 12, MERAH, teks="", extra=chr(10) + '        android:visibility="gone"')}
        </LinearLayout>
    </LinearLayout>
    <LinearLayout
        android:id="@+id/hitung_bagian"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="6dp"
        android:orientation="vertical"
        android:gravity="center">{tv("hitung_judul", 12, ABU, teks="")}
        <Chronometer
            android:id="@+id/hitung_waktu"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:maxLines="1"
            android:textColor="{GELAP}"
            {HURUF_JAM}
            {sp(40)} />{tv("hitung_ket", 11, ABU, teks="")}
    </LinearLayout>''', gravity="center"))

# ======================= LAYOUT 3: Jam (WIB / Istiwa') =======================
# 16 Des 2026: jam besar dengan zona di samping kanan, tanggal di bawah
# (format angka "Jumat Legi, 22/05/2015"), seperti widget jam pada umumnya.


def kolom_jam(id_kolom, id_jam, id_label, label):
    return f'''
        <LinearLayout
            android:id="@+id/{id_kolom}"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:gravity="center"
            android:orientation="horizontal">
          <!-- 17 Des 2026 (alfin): zona sejajar garis dasar angka jam.
               Pembungkus gravity atas agar baselineAligned LinearLayout berlaku. -->
          <LinearLayout
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:baselineAligned="true"
            android:orientation="horizontal">
            <TextClock
                android:id="@+id/{id_jam}"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:format12Hour="HH:mm"
                android:format24Hour="HH:mm"
                android:textColor="{GELAP}"
                android:textStyle="bold"
                {HURUF_JAM}
                {sp(44)} />
            <TextView
                android:id="@+id/{id_label}"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginStart="4dp"
                android:text="{label}"
                android:textColor="{GELAP}"
                android:textStyle="bold"
                {HURUF}
                {sp(14)} />
          </LinearLayout>
        </LinearLayout>'''


# 19 Des 2026 (alfin): "jarak jam dan tulisan terlalu lebar" -- baris jam
# tidak lagi memakai layout_weight (dulu mengisi seluruh tinggi widget dan
# angka jam di tengahnya, sehingga tanggal terdorong jauh ke bawah). Kini jam,
# tanggal dan lokasi menjadi satu tumpukan rapat di tengah widget, seperti
# widget Digital Falak; padding huruf tanggal juga dibuang.
RAPAT = chr(10) + '        android:includeFontPadding="false"'
tulis(RES / "layout" / "widget_jam.xml", akar("widget_jam_root", f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal">{kolom_jam("kolom_wib", "clock_wib", "label_wib", "WIB")}{kolom_jam("kolom_istiwa", "text_istiwa", "label_istiwa", "WIS")}
    </LinearLayout>{tv("jam_tanggal", 15, GELAP, tebal=True, extra=RAPAT + chr(10) + '        android:layout_marginTop="1dp"')}{tv("jam_tanggal2", 13, GELAP, extra=RAPAT + chr(10) + '        android:layout_marginTop="2dp"' + chr(10) + '        android:visibility="gone"')}{tv("label_lokasi", 10, ABU, extra=RAPAT + chr(10) + '        android:layout_marginTop="2dp"')}''', gravity="center"))

# ======================= LAYOUT 5: Tanggal =======================
# 16 Des 2026: "Tanggal" -- Masehi & Hijriyah format angka dengan hari
# pasaran; tanggal Hijriyah berganti saat Maghrib.
tulis(RES / "layout" / "widget_tanggal.xml", akar("widget_tanggal_root", f'''
    <TextView
        android:id="@+id/tgl_label"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Tanggal"
        android:letterSpacing="0.12"
        android:textColor="{ABU}"
        {sp(11)} />{tv("tgl_masehi", 17, GELAP, "match_parent", extra=chr(10) + '        android:layout_marginTop="6dp"')}
    <FrameLayout
        android:id="@+id/tgl_garis"
        android:layout_width="match_parent"
        android:layout_height="1dp"
        android:layout_marginTop="8dp"
        android:layout_marginBottom="8dp"
        android:background="#33FFFFFF" />{tv("tgl_hijri", 17, EMAS_TUA, "match_parent")}{tv("tgl_libur", 12, MERAH, "match_parent", teks="", extra=chr(10) + '        android:layout_marginTop="4dp"' + chr(10) + '        android:visibility="gone"')}''', gravity="center_vertical"))

# ======================= LAYOUT 6: Shalat Berikutnya (kecil) =======================
# 18 Des 2026 (saran disetujui alfin): widget mungil 2x1 / 2x2 --
# "Ashar 14:52 WIB" + hitung mundur; bila cukup tinggi, tanggal & lokasi.
tulis(RES / "layout" / "widget_ringkas.xml", akar("widget_ringkas_root", f'''{tv("ringkas_nama", 14, GELAP, "match_parent", tebal=True, extra=chr(10) + '        android:gravity="center"')}
    <Chronometer
        android:id="@+id/ringkas_hitung"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center"
        android:maxLines="1"
        android:textColor="{HIJAU}"
        {HURUF_JAM}
        {sp(22)} />{tv("ringkas_tanggal", 11, ABU, "match_parent", extra=chr(10) + '        android:gravity="center"' + chr(10) + '        android:layout_marginTop="4dp"')}{tv("ringkas_lokasi", 10, ABU, "match_parent", extra=chr(10) + '        android:gravity="center"')}''', gravity="center"))

# ======================= LAYOUT 7: Jadwal Shalat 2 Kolom (gaya lama) =======================
# 18 Des 2026: pengguna tablet menyukai susunan lama v1.0.56-59 (jadwal dua
# kolom kanan-kiri, latar putih). Keputusan alfin: widget terpisah gaya lama;
# widget Jadwal Shalat satu kolom tidak diubah. Baris tinggi tetap (tanpa
# layout_weight) agar tidak terpotong (pelajaran v1.0.62).
baris_dua = ["", ""]
for i in range(8):
    baris_dua[i // 4] += f'''
        <LinearLayout
            android:id="@+id/dua_row_{i}"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:orientation="horizontal"
            android:gravity="center_vertical"
            android:paddingTop="3dp"
            android:paddingBottom="3dp"
            android:paddingStart="8dp"
            android:paddingEnd="8dp">
            <TextView
                android:id="@+id/dua_nama_{i}"
                android:layout_width="0dp"
                android:layout_height="wrap_content"
                android:layout_weight="1"
                android:maxLines="1"
                android:includeFontPadding="false"
                android:text="--"
                android:textColor="{GELAP}"
                {sp(12)} />
            <TextView
                android:id="@+id/dua_jam_{i}"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:includeFontPadding="false"
                android:text="--:--"
                android:textColor="{GELAP}"
                android:textStyle="bold"
                {sp(12)} />
        </LinearLayout>'''

tulis(RES / "layout" / "widget_dua.xml", akar("widget_dua_root", f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal"
        android:gravity="center_vertical">
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:orientation="vertical">{tv("dua_lokasi", 10, ABU, "match_parent")}{tv("dua_nama", 22, HIJAU, "match_parent", True)}{tv("dua_jam", 15, GELAP, "match_parent", True)}
        </LinearLayout>
        <LinearLayout
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:gravity="end"
            android:orientation="vertical">{tv("dua_judul", 10, ABU, teks="")}
            <Chronometer
                android:id="@+id/dua_hitung"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="{GELAP}"
                {HURUF_JAM}
                {sp(24)} />
        </LinearLayout>
    </LinearLayout>{tv("dua_tanggal", 11, ABU, "match_parent", extra=chr(10) + '        android:layout_marginTop="4dp"')}
    <LinearLayout
        android:id="@+id/dua_daftar"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:orientation="horizontal">
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:layout_marginEnd="6dp"
            android:orientation="vertical">{baris_dua[0]}
        </LinearLayout>
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:layout_marginStart="6dp"
            android:orientation="vertical">{baris_dua[1]}
        </LinearLayout>
    </LinearLayout>{FOOTER}'''))

# ======================= LAYOUT 4: Kalender Bulan =======================
nama_hari = ["Ahad", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"]
latar_hari = ["ahad", "biasa", "biasa", "biasa", "biasa", "jumat", "biasa"]
kepala = ""
for k in range(7):
    kepala += f'''
        <TextView
            android:id="@+id/kal_head_{k}"
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:layout_weight="1"
            android:layout_marginStart="1.5dp"
            android:layout_marginEnd="1.5dp"
            android:background="@drawable/widget_hari_{latar_hari[k]}"
            android:gravity="center"
            android:maxLines="1"
            android:text="{nama_hari[k]}"
            android:textColor="#FFFFFF"
            android:textStyle="bold"
            {sp(9)} />'''
kisi = ""
for r in range(6):
    sel = ""
    for k in range(7):
        sel += f'''
            <TextView
                android:id="@+id/kal_cell_{r * 7 + k}"
                android:layout_width="0dp"
                android:layout_height="match_parent"
                android:layout_weight="1"
                android:layout_margin="1dp"
                android:gravity="center"
                android:maxLines="3"
                android:textColor="{GELAP}"
                android:lineSpacingMultiplier="0.85"
                {sp(11)} />'''
    kisi += f'''
    <LinearLayout
        android:id="@+id/kal_row_{r}"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:orientation="horizontal">{sel}
    </LinearLayout>'''
tulis(RES / "layout" / "widget_kalender_bulan.xml", akar("widget_kalbln_root", f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal"
        android:gravity="center_vertical">{tv("kalbln_judul", 15, HIJAU, tebal=True)}
        <TextView
            android:id="@+id/kalbln_sub"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:layout_marginStart="8dp"
            android:gravity="end"
            android:maxLines="1"
            android:ellipsize="end"
            android:textColor="{EMAS_TUA}"
            android:textStyle="bold"
            {HURUF}
            {sp(10)} />
    </LinearLayout>
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="20dp"
        android:layout_marginTop="4dp"
        android:layout_marginBottom="2dp"
        android:orientation="horizontal">{kepala}
    </LinearLayout>{kisi}{FOOTER}'''))

# Varian "_bayang": teks diberi bayangan agar terbaca di atas wallpaper
# (dipakai bila latar gelap / tembus pandang >= 50%).
for l in ("widget_waktu", "widget_hitung", "widget_jam", "widget_kalender_bulan", "widget_tanggal", "widget_ringkas", "widget_dua"):
    x = (RES / "layout" / f"{l}.xml").read_text()
    x = re.sub(r"<(TextView|TextClock|Chronometer)\b", lambda m: f"<{m.group(1)} {BAYANGAN}", x)
    tulis(RES / "layout" / f"{l}_bayang.xml", x)

# ======================= INFO XML =======================


def info(nama, w, h, layout, gambar, sel_w, sel_h, min_w=110, min_h=50):
    pv = f"@drawable/widget_preview_{gambar}" if (RES / "drawable-nodpi" / f"widget_preview_{gambar}.png").exists() \
        else "@mipmap/ic_launcher"
    tulis(RES / "xml" / f"{nama}.xml", f'''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="{w}dp"
    android:minHeight="{h}dp"
    android:minResizeWidth="{min_w}dp"
    android:minResizeHeight="{min_h}dp"
    android:updatePeriodMillis="1800000"
    android:resizeMode="horizontal|vertical"
    android:previewImage="{pv}"
    android:targetCellWidth="{sel_w}"
    android:targetCellHeight="{sel_h}"
    android:initialLayout="@layout/{layout}"
    android:configure="{PKG}.WidgetAturActivity"
    android:widgetFeatures="reconfigurable"
    android:widgetCategory="home_screen">
</appwidget-provider>
''')


info("widget_jadwal_info", 250, 250, "widget_waktu", "waktu", 4, 4)
info("widget_hitung_info", 250, 180, "widget_hitung", "hitung", 4, 3)
info("widget_jam_info", 250, 110, "widget_jam", "jam", 4, 2)
info("widget_kalender_bulan_info", 250, 250, "widget_kalender_bulan", "kalender_bulan", 4, 4)
info("widget_tanggal_info", 250, 110, "widget_tanggal", "tanggal", 4, 2)
info("widget_ringkas_info", 110, 50, "widget_ringkas", "ringkas", 2, 1, 70, 40)
info("widget_dua_info", 250, 180, "widget_dua", "dua", 4, 3)

# ======================= KOTLIN: bersama =======================
UMUM = r'''package @@PKG@@

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * Data harian dari aplikasi (kunci "harian_data", 100 hari ke depan sejak 18 Des 2026):
 * "yyyy-mm-dd#hariH#namaBulanH#tahunH#Nama|HH:mm;Nama|HH:mm;...#libur" (libur boleh kosong/tidak ada).
 * Widget berganti waktu shalat/tanggal SENDIRI tanpa aplikasi dibuka.
 */
object DataHarian {
    class Hari(val ymd: String, val hariH: String, val bulanH: String, val tahunH: String, val jadwal: List<Pair<String, String>>,
               val libur: String = "")

    val namaHari = arrayOf("Ahad", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu")
    val namaPasaran = arrayOf("Legi", "Pahing", "Pon", "Wage", "Kliwon")
    val namaBulan = arrayOf("Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember")

    fun ymd(c: Calendar): String = String.format(Locale.US, "%04d-%02d-%02d",
        c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))

    fun cari(data: SharedPreferences, c: Calendar): Hari? {
        val k = ymd(c)
        for (baris in (data.getString("harian_data", "") ?: "").split("\n")) {
            val p = baris.split("#")
            if (p.size >= 5 && p[0] == k) {
                val j = p[4].split(";").filter { it.contains("|") }.map { val q = it.split("|"); Pair(q[0], q[1]) }
                return Hari(p[0], p[1], p[2], p[3], j, p.getOrNull(5) ?: "")
            }
        }
        return null
    }

    fun hijriah(h: Hari): String = h.hariH + " " + h.bulanH + " " + h.tahunH + " H"

    /** Nama hari libur nasional / cuti bersama pada tanggal [c], atau "". */
    fun libur(data: SharedPreferences, c: Calendar): String = cari(data, c)?.libur ?: ""

    val namaBulanH = arrayOf("Muharram", "Safar", "Rabiul Awwal", "Rabiul Akhir", "Jumadil Awwal", "Jumadil Akhir",
        "Rajab", "Sya'ban", "Ramadhan", "Syawal", "Dzulqa'dah", "Dzulhijjah")

    private fun menitDari(jam: String): Int? {
        val p = jam.split(":"); if (p.size != 2) return null
        return (p[0].toIntOrNull() ?: return null) * 60 + (p[1].toIntOrNull() ?: return null)
    }

    /** Selisih jam Istiwa' terhadap waktu daerah (menit), dikirim aplikasi. */
    fun selisihIstiwaMenit(data: SharedPreferences): Int =
        Math.round(data.getString("jam_istiwa_offset_menit", "0")?.toDoubleOrNull() ?: 0.0).toInt()

    /** "HH:mm" digeser [menit] (untuk menampilkan jadwal dalam jam Istiwa'). */
    fun geserJam(jam: String, menit: Int): String {
        val m = menitDari(jam) ?: return jam
        val t = ((m + menit) % 1440 + 1440) % 1440
        return String.format(Locale.US, "%02d:%02d", t / 60, t % 60)
    }

    /** Waktu berikutnya di daftar jadwal (semua 8 waktu): (nama, saat ms, indeks hari ini atau -1 bila besok). */
    fun titikBerikutnya(data: SharedPreferences, c: Calendar): Triple<String, Long, Int>? {
        fun saat(hari: Calendar, jam: String): Long? {
            val m = menitDari(jam) ?: return null
            return (hari.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, m / 60); set(Calendar.MINUTE, m % 60); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }.timeInMillis
        }
        val hariIni = jadwalHariIni(data, c)
        hariIni.forEachIndexed { i, (nama, jam) -> val t = saat(c, jam); if (t != null && t > c.timeInMillis) return Triple(nama, t, i) }
        val besok = (c.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }
        val b = cari(data, besok)?.jadwal?.firstOrNull() ?: return null
        val t = saat(besok, b.second) ?: return null
        return Triple(b.first, t, -1)
    }

    /** "17/07/2026" */
    fun masehiAngka(c: Calendar): String = String.format(Locale.US, "%02d/%02d/%04d",
        c.get(Calendar.DAY_OF_MONTH), c.get(Calendar.MONTH) + 1, c.get(Calendar.YEAR))

    /**
     * Tanggal Hijriyah yang berlaku SEKARANG: berganti saat Maghrib (hari
     * Hijriyah dimulai Maghrib). Hasil: (hari pasaran, "dd/mm/yyyy") atau null.
     */
    fun hijriSekarang(data: SharedPreferences, c: Calendar): Pair<String, String>? {
        val maghrib = cari(data, c)?.jadwal?.firstOrNull { it.first == "Maghrib" }?.second?.let { menitDari(it) }
        val menitKini = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
        val hari = if (maghrib != null && menitKini >= maghrib) (c.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) } else c
        val h = cari(data, hari) ?: return null
        val bulan = namaBulanH.indexOf(h.bulanH) + 1
        val tgl = if (bulan > 0) String.format(Locale.US, "%02d/%02d/%s", h.hariH.toIntOrNull() ?: 0, bulan, h.tahunH)
            else h.hariH + " " + h.bulanH + " " + h.tahunH
        return Pair(hariPasaran(hari), tgl)
    }

    fun hijriahHariIni(data: SharedPreferences, c: Calendar): String {
        val h = cari(data, c)
        return if (h != null) hijriah(h) else (data.getString("kal_tanggal_hijri", "--") ?: "--")
    }

    fun pasaran(c: Calendar): String {
        val hariEpoch = (c.timeInMillis + c.timeZone.getOffset(c.timeInMillis).toLong()) / 86400000L
        return namaPasaran[(((hariEpoch + 3L) % 5L + 5L) % 5L).toInt()]
    }

    fun hariPasaran(c: Calendar): String = namaHari[c.get(Calendar.DAY_OF_WEEK) - 1] + " " + pasaran(c)

    /** "Selasa Pon, 8 Desember 2026" */
    fun masehiPanjang(c: Calendar): String = hariPasaran(c) + ", " + c.get(Calendar.DAY_OF_MONTH) + " " +
        namaBulan[c.get(Calendar.MONTH)] + " " + c.get(Calendar.YEAR)

    fun jadwalHariIni(data: SharedPreferences, c: Calendar): List<Pair<String, String>> {
        cari(data, c)?.let { return it.jadwal }
        val hariIni = ymd(c)
        if (hariIni != (data.getString("jadwal_ymd", "") ?: "")) return emptyList()
        return (data.getString("jadwal_data", "") ?: "").split(";").filter { it.contains("|") }.map {
            val p = it.split("|"); Pair(p[0], p[1])
        }
    }

    /** Waktu shalat berikutnya: (nama, jam, besok?) atau null bila data tidak ada. */
    fun berikutnya(data: SharedPreferences, c: Calendar): Triple<String, String, Boolean>? {
        val skrg = String.format(Locale.US, "%02d:%02d", c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))
        val fardhu = setOf("Subuh", "Dzuhur", "Dhuhur", "Ashar", "Maghrib", "Isya'", "Isya")
        jadwalHariIni(data, c).firstOrNull { it.first in fardhu && it.second > skrg }?.let { return Triple(it.first, it.second, false) }
        val besok = (c.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }
        val b = cari(data, besok)?.jadwal?.firstOrNull { it.first in fardhu } ?: return null
        return Triple(b.first, b.second, true)
    }

    /**
     * Hitung mundur: di dalam waktu shalat -> "Waktu X habis dalam" (Subuh
     * habis saat Terbit, Isya' saat Subuh); di antara Terbit dan Dzuhur ->
     * "Dzuhur masuk dalam". Hasil: (judul, saat target ms, "Nama HH:mm").
     */
    fun hitungMundur(data: SharedPreferences, c: Calendar): Triple<String, Long, String>? {
        val dipakai = setOf("Subuh", "Terbit", "Dzuhur", "Dhuhur", "Ashar", "Maghrib", "Isya'", "Isya")
        val titik = ArrayList<Triple<String, Long, String>>()
        for (geser in -1..1) {
            val hari = (c.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, geser) }
            val h = cari(data, hari) ?: continue
            for ((nama, jam) in h.jadwal) {
                if (nama !in dipakai) continue
                val p = jam.split(":")
                if (p.size != 2) continue
                val t = (hari.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, p[0].toInt()); set(Calendar.MINUTE, p[1].toInt())
                    set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                }
                titik.add(Triple(nama, t.timeInMillis, jam))
            }
        }
        titik.sortBy { it.second }
        val i = titik.indexOfFirst { it.second > c.timeInMillis }
        if (i < 0) return null
        val berikut = titik[i]
        val sebelum = if (i > 0) titik[i - 1] else null
        val judul = if (sebelum != null && sebelum.first != "Terbit") "Waktu " + sebelum.first + " habis dalam"
            else berikut.first + " masuk dalam"
        return Triple(judul, berikut.second, berikut.first + " " + berikut.third)
    }
}

/** Membangunkan semua widget tiap pergantian waktu shalat & tengah malam. */
object PenjadwalWidget {
    private const val AKSI = "com.lflirboyo.pencari_kecamatan.WIDGET_TICK"

    val semuaProvider = listOf(
        WidgetJadwalProvider::class.java, WidgetHitungProvider::class.java,
        WidgetJamProvider::class.java, WidgetKalenderBulanProvider::class.java, WidgetTanggalProvider::class.java,
        WidgetRingkasProvider::class.java, WidgetDuaKolomProvider::class.java
    )

    fun jadwalkan(context: Context, data: SharedPreferences) {
        try {
            val now = Calendar.getInstance()
            val besok = (now.clone() as Calendar).apply {
                add(Calendar.DAY_OF_MONTH, 1); set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 30); set(Calendar.MILLISECOND, 0)
            }
            var target = besok.timeInMillis
            DataHarian.cari(data, now)?.jadwal?.forEach { (_, jam) ->
                val p = jam.split(":")
                if (p.size == 2) {
                    val t = (now.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, p[0].toInt()); set(Calendar.MINUTE, p[1].toInt())
                        set(Calendar.SECOND, 2); set(Calendar.MILLISECOND, 0)
                    }.timeInMillis
                    if (t > now.timeInMillis && t < target) target = t
                }
            }
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, WidgetTickReceiver::class.java).setAction(AKSI)
            val pi = PendingIntent.getBroadcast(context, 7301, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            try {
                if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, target, pi)
                } else if (Build.VERSION.SDK_INT >= 23) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, target, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, target, pi)
                }
            } catch (e: SecurityException) {
                am.set(AlarmManager.RTC_WAKEUP, target, pi)
            }
        } catch (e: Exception) {
        }
    }

    fun perbarui(context: Context, cls: Class<*>, ids: IntArray) {
        if (ids.isEmpty()) return
        context.sendBroadcast(Intent(context, cls).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids))
    }

    fun perbaruiSemua(context: Context) {
        val m = AppWidgetManager.getInstance(context)
        for (cls in semuaProvider) perbarui(context, cls, m.getAppWidgetIds(ComponentName(context, cls)))
    }
}

class WidgetTickReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        PenjadwalWidget.perbaruiSemua(context)
        PenjadwalWidget.jadwalkan(context, HomeWidgetPlugin.getData(context))
    }
}

/** Ketukan pada widget -> Toast "Ashar kurang 1 jam 23 menit lagi (14:52 WIB)". */
class WidgetKetukReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val data = HomeWidgetPlugin.getData(context)
        val now = Calendar.getInstance()
        val b = DataHarian.titikBerikutnya(data, now)
        val pesan = if (b == null) "Jadwal belum tersedia. Buka aplikasi AFLAK sekali untuk memuat jadwal." else {
            val menit = ((b.second - now.timeInMillis + 59999L) / 60000L).toInt()
            val sisa = if (menit >= 60) (menit / 60).toString() + " jam " + (menit % 60) + " menit" else menit.toString() + " menit"
            val jam = String.format(Locale.US, "%02d:%02d", Calendar.getInstance().apply { timeInMillis = b.second }.get(Calendar.HOUR_OF_DAY),
                Calendar.getInstance().apply { timeInMillis = b.second }.get(Calendar.MINUTE))
            b.first + " kurang " + sisa + " lagi (" + jam + " " + Gaya.zona(data) + ")"
        }
        android.widget.Toast.makeText(context.applicationContext, pesan, android.widget.Toast.LENGTH_LONG).show()
    }
}

/** Ukuran widget (dp) dan skala teks terhadap ukuran dasar. */
object SkalaWidget {
    /**
     * Ukuran widget (dp): lebar MIN_WIDTH, tinggi = yang TERKECIL dari
     * MIN_HEIGHT/MAX_HEIGHT (17 Des 2026: sebagian launcher melaporkan
     * MAX_HEIGHT lebih besar dari tinggi sebenarnya -> teks terpotong).
     */
    fun ukuran(m: AppWidgetManager, id: Int): Pair<Int, Int> {
        val o = m.getAppWidgetOptions(id)
        val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val h1 = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val h2 = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        val h = if (h1 > 0 && h2 > 0) minOf(h1, h2) else maxOf(h1, h2)
        return Pair(w, h)
    }

    /** Skala ukuran huruf pengguna (Pengaturan > Tampilan > Ukuran font). */
    fun skalaHuruf(): Float = android.content.res.Resources.getSystem().configuration.fontScale.coerceIn(0.8f, 2f)

    /** Skala agar isi (tinggi [dasarH] dp pada skala 1, termasuk jarak tepi) muat. */
    fun skala(m: AppWidgetManager, id: Int, dasarW: Float, dasarH: Float): Float {
        val (w, h) = ukuran(m, id)
        if (w <= 0 || h <= 0) return 1f
        return minOf(w / (dasarW * skalaHuruf()), h / (dasarH * skalaHuruf())).coerceIn(0.55f, 2.5f)
    }

    fun terapkanS(v: RemoteViews, s: Float, ukuran: Map<Int, Float>) {
        ukuran.forEach { (vid, sp) -> v.setTextViewTextSize(vid, TypedValue.COMPLEX_UNIT_SP, sp * s) }
    }

    fun terapkan(v: RemoteViews, m: AppWidgetManager, id: Int, dasarW: Float, dasarH: Float, ukuran: Map<Int, Float>) =
        terapkanS(v, skala(m, id, dasarW, dasarH), ukuran)
}

/**
 * Pengaturan per widget (WidgetAturActivity), kunci "w<id>_<nama>":
 * latar (terang/gelap), opak (0..100; 0 = transparan), warna (#RRGGBB),
 * jam (keduanya/istiwa/wib), tanggal (masehi/hijriah/keduanya).
 * Bila belum diatur: bawaan aplikasi (menu palet Beranda) lalu bawaan jenis widget.
 */
class Gaya(private val d: SharedPreferences, private val id: Int, private val opakBawaan: Int,
           private val ikutGlobal: Boolean = true) {
    private fun ambil(kunci: String, global: String?, bawaan: String): String =
        d.getString("w" + id + "_" + kunci, null) ?: (if (global != null) d.getString(global, null) else null) ?: bawaan

    val latar: String get() = ambil("latar", if (ikutGlobal) "widget_latar" else null, "terang")
    // 16 Des 2026 (alfin): bawaan SEMUA widget transparan; menu palet Beranda
    // (widget_latar_opak) menjadi bawaan untuk semua widget.
    // Jadwal Shalat 2 Kolom (gaya lama) tidak ikut bawaan global: tetap putih.
    val opak: Int get() = (ambil("opak", if (ikutGlobal) "widget_latar_opak" else null, opakBawaan.toString()).toIntOrNull() ?: opakBawaan).coerceIn(0, 100)
    val gelap: Boolean get() = latar == "gelap"
    val teksTerang: Boolean get() = gelap || opak < 50
    val jam: String get() = ambil("jam", null, "keduanya")
    /** Zona jam & jadwal di widget Jadwal Shalat: "wib" (waktu daerah) atau "istiwa". */
    val zonaJadwal: String get() = ambil("zona", null, "wib")
    val tanggal: String get() = ambil("tanggal", "widget_jam_tanggal", "keduanya")

    /** Warna teks utama: pilihan pengguna, atau bawaan sesuai latar. */
    val warnaUtama: Int get() {
        val bawaan = if (teksTerang) "#FFFFFF" else "@@GELAP@@"
        return try { Color.parseColor(ambil("warna", if (teksTerang) "widget_jam_warna" else null, bawaan)) }
            catch (e: Exception) { Color.parseColor(bawaan) }
    }

    fun redup(alpha: Int): Int = (warnaUtama and 0x00FFFFFF) or (alpha shl 24)

    /** Warna aksen: versi gelap di latar terang, versi terang di latar gelap. */
    fun aksen(diTerang: String, diGelap: String): Int = Color.parseColor(if (teksTerang) diGelap else diTerang)

    fun layout(context: Context, nama: String): Int {
        val v = if (teksTerang) context.resources.getIdentifier(nama + "_bayang", "layout", context.packageName) else 0
        return if (v != 0) v else context.resources.getIdentifier(nama, "layout", context.packageName)
    }

    fun pasangLatar(context: Context, views: RemoteViews, rootId: Int, adaFooter: Boolean) {
        val o = (opak + 12) / 25 * 25
        val nama = if (o <= 0) "widget_bg_0" else "widget_bg_" + (if (gelap) "g" else "t") + o
        val r = context.resources.getIdentifier(nama, "drawable", context.packageName)
        if (r != 0) views.setInt(rootId, "setBackgroundResource", r)
        if (adaFooter) views.setTextColor(R.id.widget_footer, if (teksTerang) redup(0x99) else Color.parseColor("#8C0D5C3A"))
    }

    companion object {
        /**
         * Widget diketuk: TIDAK membuka aplikasi, tetapi menampilkan pesan
         * singkat berapa lama lagi waktu shalat berikutnya (16 Des 2026, alfin).
         */
        fun buka(context: Context, views: RemoteViews, rootId: Int) {
            val i = Intent(context, WidgetKetukReceiver::class.java).setAction("com.lflirboyo.pencari_kecamatan.WIDGET_KETUK")
            views.setOnClickPendingIntent(rootId, PendingIntent.getBroadcast(context, 7310, i,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        }

        /** Format 12/24 jam; WIB dan Istiwa' diatur terpisah di aplikasi (15 Des 2026). */
        /** Tombol atur di widget: membuka pengaturan widget ini (semua versi Android). */
        fun atur(context: Context, id: Int): PendingIntent {
            val i = Intent(context, WidgetAturActivity::class.java)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                .setData(android.net.Uri.parse("aflak://widget/atur/" + id))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(context, 9000 + id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        fun format(data: SharedPreferences, istiwa: Boolean = false): String {
            val wib = data.getString("widget_format_24", "1") ?: "1"
            val v = if (istiwa) (data.getString("widget_format_24_istiwa", null) ?: wib) else wib
            return if (v == "0") "h:mm" else "HH:mm"
        }

        /** Zona Istiwa' dari aplikasi; cadangan: zona HP + offset menit. */
        fun zonaIstiwa(data: SharedPreferences): String {
            val tz = data.getString("istiwa_tz", "") ?: ""
            if (tz.isNotEmpty()) return tz
            val offsetMenit = data.getString("jam_istiwa_offset_menit", "0")?.toDoubleOrNull() ?: 0.0
            val total = Math.round(TimeZone.getDefault().getOffset(System.currentTimeMillis()) / 60000.0 + offsetMenit).toInt()
            val a = Math.abs(total)
            return String.format(Locale.US, "GMT%s%02d:%02d", if (total < 0) "-" else "+", a / 60, a % 60)
        }

        fun zona(data: SharedPreferences): String =
            data.getString("harian_zona", null) ?: (data.getString("jadwal_zona", null) ?: (data.getString("shalat_zona", "WIB") ?: "WIB"))

        fun lokasi(data: SharedPreferences): String =
            data.getString("harian_lokasi", null) ?: (data.getString("jadwal_lokasi", null) ?: (data.getString("jam_lokasi_label", "") ?: ""))
    }
}
'''

# ======================= KOTLIN: Waktu Shalat =======================
WAKTU = r'''package @@PKG@@

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Jadwal Shalat (16 Des 2026): jam besar (WIB atau Istiwa', pilihan per
 * widget) + zona, judul + chip hitung mundur ke waktu berikutnya + tombol
 * atur, lokasi, lalu daftar 8 waktu (dalam zona yang sama). Bila widget
 * pendek, daftar disembunyikan.
 */
class WidgetJadwalProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = java.util.Calendar.getInstance()
        val jadwal = DataHarian.jadwalHariIni(widgetData, now)
        val berikut = DataHarian.titikBerikutnya(widgetData, now)
        val zonaDaerah = Gaya.zona(widgetData)
        val lokasi = Gaya.lokasi(widgetData)
        val selisihIstiwa = DataHarian.selisihIstiwaMenit(widgetData)

        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_waktu"))
            g.pasangLatar(context, views, R.id.widget_waktu_root, false)
            val utama = g.warnaUtama
            val redup = g.redup(0xB3)
            val aksen = g.aksen("@@HIJAU@@", "#FFD97A")
            val istiwa = g.zonaJadwal == "istiwa"
            val labelZona = if (istiwa) "WIS" else zonaDaerah
            fun tampil(jam: String) = if (istiwa) DataHarian.geserJam(jam, selisihIstiwa) else jam

            // Jam besar ikut zona pilihan (TextClock berjalan sendiri).
            val f = Gaya.format(widgetData, istiwa)
            views.setCharSequence(R.id.waktu_jam_besar, "setFormat12Hour", f)
            views.setCharSequence(R.id.waktu_jam_besar, "setFormat24Hour", f)
            views.setString(R.id.waktu_jam_besar, "setTimeZone", if (istiwa) Gaya.zonaIstiwa(widgetData) else null)
            views.setTextViewText(R.id.waktu_zona, labelZona)
            views.setTextViewText(R.id.waktu_lokasi, if (lokasi.isEmpty()) "Buka aplikasi untuk memuat lokasi" else lokasi)

            if (berikut != null) {
                val sisa = berikut.second - System.currentTimeMillis()
                views.setChronometer(R.id.waktu_hitung, SystemClock.elapsedRealtime() + sisa, berikut.first + " -%s", true)
                if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(R.id.waktu_hitung, true)
                views.setViewVisibility(R.id.waktu_hitung, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.waktu_hitung, View.GONE)
            }

            views.setTextColor(R.id.waktu_jam_besar, utama)
            views.setTextColor(R.id.waktu_zona, redup)
            views.setTextColor(R.id.waktu_judul_jadwal, utama)
            views.setTextColor(R.id.waktu_hitung, aksen)
            views.setTextColor(R.id.waktu_lokasi, redup)
            views.setInt(R.id.waktu_garis, "setBackgroundColor", g.redup(0x40))
            views.setInt(R.id.waktu_atur, "setColorFilter", redup)

            // 17 Des 2026: ukuran dihitung agar TIDAK terpotong (laporan alfin):
            // skala huruf dari lebar, lalu jumlah baris jadwal yang muat di
            // sisa tinggi; baris yang tampil dimulai dari waktu berikutnya.
            val (lebar, tinggi) = SkalaWidget.ukuran(appWidgetManager, widgetId)
            val fs = SkalaWidget.skalaHuruf()
            var sk = if (lebar > 0) (lebar / (250f * fs)).coerceIn(0.7f, 1.15f) else 1f
            fun kepala(x: Float) = 24f + fs * x * (40f * 1.18f + 11f * 1.3f + 16f * 1.3f + 11f * 1.3f) + 6f + 8f + 9f + 2f + 10f
            if (tinggi > 0) while (sk > 0.6f && kepala(sk) > tinggi) sk -= 0.05f
            val tinggiBaris = fs * sk * 14f * 1.2f + 4f
            val muat = if (tinggi <= 0) 8 else ((tinggi - kepala(sk)) / tinggiBaris).toInt().coerceIn(0, 8)
            val jumlah = minOf(muat, jadwal.size)
            val tampilDaftar = jumlah >= 2
            val idxBerikut = berikut?.third ?: -1
            val mulai = if (!tampilDaftar || jumlah >= jadwal.size) 0
                else (if (idxBerikut < 0) 0 else idxBerikut - 1).coerceIn(0, jadwal.size - jumlah)
            views.setViewVisibility(R.id.jadwal_daftar, if (tampilDaftar) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.waktu_garis, if (tampilDaftar) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.waktu_logo, if (lebar in 1..259) View.GONE else View.VISIBLE)
            for (r in 0 until 8) {
                val rowId = context.resources.getIdentifier("jadwal_row_" + r, "id", context.packageName)
                val namaId = context.resources.getIdentifier("jadwal_nama_" + r, "id", context.packageName)
                val jamId = context.resources.getIdentifier("jadwal_jam_" + r, "id", context.packageName)
                val i = mulai + r
                if (tampilDaftar && r < jumlah && i < jadwal.size) {
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(namaId, jadwal[i].first)
                    views.setTextViewText(jamId, tampil(jadwal[i].second) + " " + labelZona)
                    val sorot = i == idxBerikut
                    views.setTextColor(namaId, if (sorot) aksen else utama)
                    views.setTextColor(jamId, if (sorot) aksen else utama)
                    views.setInt(rowId, "setBackgroundResource",
                        if (!sorot) android.R.color.transparent
                        else if (g.teksTerang) R.drawable.widget_row_highlight_g else R.drawable.widget_row_highlight)
                } else {
                    views.setViewVisibility(rowId, View.GONE)
                }
            }
            Gaya.buka(context, views, R.id.widget_waktu_root)
            views.setOnClickPendingIntent(R.id.waktu_atur, Gaya.atur(context, widgetId))
            SkalaWidget.terapkanS(views, sk,
                mapOf(R.id.waktu_jam_besar to 40f, R.id.waktu_zona to 11f, R.id.waktu_judul_jadwal to 16f,
                    R.id.waktu_hitung to 12f, R.id.waktu_lokasi to 11f) +
                (0 until 8).flatMap { r -> listOf(
                    context.resources.getIdentifier("jadwal_nama_" + r, "id", context.packageName) to 14f,
                    context.resources.getIdentifier("jadwal_jam_" + r, "id", context.packageName) to 14f) })
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Kalender & Hitung Mundur =======================
HITUNG = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Kalender (tanggal besar) & hitung mundur waktu shalat; pendek -> tanggal saja. */
class WidgetHitungProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = java.util.Calendar.getInstance()
        val hm = DataHarian.hitungMundur(widgetData, now)
        val libur = DataHarian.libur(widgetData, now)
        val tambahLibur = if (libur.isEmpty()) 0f else 18f
        val zona = Gaya.zona(widgetData)
        val lokasi = Gaya.lokasi(widgetData)
        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_hitung"))
            g.pasangLatar(context, views, R.id.widget_hitung_root, false)
            val utama = g.warnaUtama
            val redup = g.redup(0xCC)

            views.setTextViewText(R.id.hitung_angka, now.get(java.util.Calendar.DAY_OF_MONTH).toString())
            views.setTextViewText(R.id.hitung_hari, DataHarian.hariPasaran(now))
            views.setTextViewText(R.id.hitung_masehi, DataHarian.namaBulan[now.get(java.util.Calendar.MONTH)] + " " + now.get(java.util.Calendar.YEAR))
            views.setTextViewText(R.id.hitung_hijri, DataHarian.hijriahHariIni(widgetData, now))
            views.setTextColor(R.id.hitung_angka, g.aksen("@@HIJAU@@", "#FFFFFF").let { if (g.teksTerang) utama else it })
            views.setTextColor(R.id.hitung_hari, utama)
            views.setTextColor(R.id.hitung_masehi, utama)
            views.setTextColor(R.id.hitung_hijri, if (g.teksTerang) utama else g.aksen("@@HIJAU@@", "@@EMAS@@"))
            // Tanggal: masehi saja / hijriah saja / keduanya.
            views.setViewVisibility(R.id.hitung_masehi, if (g.tanggal == "hijriah") View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.hitung_hijri, if (g.tanggal == "masehi") View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.hitung_libur, libur)
            views.setViewVisibility(R.id.hitung_libur, if (libur.isEmpty()) View.GONE else View.VISIBLE)
            views.setTextColor(R.id.hitung_libur, g.aksen("@@MERAH@@", "#FF8A80"))

            // Skala dihitung dari tinggi isi sebenarnya (17 Des 2026: dulu baris
            // Hijriyah bertumpuk dengan judul hitung mundur di HP tertentu).
            val sPenuh = SkalaWidget.skala(appWidgetManager, widgetId, 250f, 24f + 64f + tambahLibur + 6f + 78f)
            val pendek = sPenuh < 0.7f
            views.setViewVisibility(R.id.hitung_bagian, if (pendek) View.GONE else View.VISIBLE)
            if (hm != null) {
                views.setTextViewText(R.id.hitung_judul, hm.first)
                views.setChronometer(R.id.hitung_waktu, SystemClock.elapsedRealtime() + (hm.second - System.currentTimeMillis()), null, true)
                if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(R.id.hitung_waktu, true)
                views.setTextViewText(R.id.hitung_ket, if (lokasi.isEmpty()) hm.third + " " + zona else hm.third + " " + zona + " • " + lokasi)
            } else {
                views.setTextViewText(R.id.hitung_judul, "Buka aplikasi untuk memuat jadwal")
                views.setChronometer(R.id.hitung_waktu, SystemClock.elapsedRealtime(), "--:--", false)
                views.setTextViewText(R.id.hitung_ket, "")
            }
            views.setTextColor(R.id.hitung_judul, redup)
            views.setTextColor(R.id.hitung_waktu, utama)
            views.setTextColor(R.id.hitung_ket, redup)
            Gaya.buka(context, views, R.id.widget_hitung_root)
            val sk = if (pendek) SkalaWidget.skala(appWidgetManager, widgetId, 250f, 24f + 64f + tambahLibur) else sPenuh
            SkalaWidget.terapkanS(views, sk,
                mapOf(R.id.hitung_angka to 54f, R.id.hitung_hari to 18f, R.id.hitung_masehi to 15f, R.id.hitung_hijri to 15f,
                    R.id.hitung_libur to 12f,
                    R.id.hitung_judul to 12f, R.id.hitung_waktu to 40f, R.id.hitung_ket to 11f))
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Jam =======================
JAM = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Jam WIB & Istiwa' (atau salah satu), transparan bawaan. */
class WidgetJamProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = java.util.Calendar.getInstance()
        val tz = Gaya.zonaIstiwa(widgetData)
        val f = Gaya.format(widgetData)
        val fIstiwa = Gaya.format(widgetData, true)
        val zona = Gaya.zona(widgetData)
        val lokasi = widgetData.getString("jam_lokasi_label", null) ?: Gaya.lokasi(widgetData)
        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_jam"))
            g.pasangLatar(context, views, R.id.widget_jam_root, false)
            val utama = g.warnaUtama
            val redup = g.redup(0xD9)

            // Tanggal format angka: "Jumat Legi, 22/05/2026 M." / "Sabtu Pahing, 03/02/1448 H."
            // (Hijriyah berganti saat Maghrib).
            val hs = DataHarian.hijriSekarang(widgetData, now)
            val masehi = DataHarian.hariPasaran(now) + ", " + DataHarian.masehiAngka(now)
            val hijri = if (hs != null) hs.first + ", " + hs.second + " H." else DataHarian.hijriahHariIni(widgetData, now)
            when (g.tanggal) {
                "hijriah" -> { views.setTextViewText(R.id.jam_tanggal, hijri); views.setViewVisibility(R.id.jam_tanggal2, View.GONE) }
                "masehi" -> { views.setTextViewText(R.id.jam_tanggal, masehi); views.setViewVisibility(R.id.jam_tanggal2, View.GONE) }
                else -> {
                    views.setTextViewText(R.id.jam_tanggal, masehi + " M.")
                    views.setTextViewText(R.id.jam_tanggal2, hijri)
                    views.setViewVisibility(R.id.jam_tanggal2, View.VISIBLE)
                }
            }
            val mode = g.jam
            views.setViewVisibility(R.id.kolom_wib, if (mode == "istiwa") View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.kolom_istiwa, if (mode == "wib") View.GONE else View.VISIBLE)
            // 19 Des 2026 (alfin): "tulisan WIS kurang lurus dengan angka jam".
            // Zona kini ditulis di dalam TextClock yang sama (huruf diperkecil
            // dengan RelativeSizeSpan), jadi pasti segaris dasar dengan angka.
            // TextView label_wib/label_istiwa disembunyikan.
            val besarJam = if (mode == "keduanya") 30f else 60f
            val besarLabel = if (mode == "keduanya") 11f else 18f
            views.setViewVisibility(R.id.label_wib, View.GONE)
            views.setViewVisibility(R.id.label_istiwa, View.GONE)
            views.setString(R.id.text_istiwa, "setTimeZone", tz)
            for ((id, fz) in listOf(R.id.clock_wib to Pair(f, zona), R.id.text_istiwa to Pair(fIstiwa, "WIS"))) {
                val fmt = denganZona(fz.first, fz.second, besarLabel / besarJam)
                views.setCharSequence(id, "setFormat12Hour", fmt)
                views.setCharSequence(id, "setFormat24Hour", fmt)
                views.setTextColor(id, utama)
            }
            views.setTextViewText(R.id.label_lokasi, lokasi)
            views.setTextColor(R.id.jam_tanggal, utama)
            views.setTextColor(R.id.jam_tanggal2, if (g.teksTerang) g.aksen("@@EMAS_TUA@@", "#FFD97A") else g.redup(0xE6))
            views.setTextColor(R.id.label_wib, utama)
            views.setTextColor(R.id.label_istiwa, utama)
            views.setTextColor(R.id.label_lokasi, g.redup(0xB3))
            Gaya.buka(context, views, R.id.widget_jam_root)
            SkalaWidget.terapkan(views, appWidgetManager, widgetId, 250f, if (mode == "keduanya") 112f else 150f,
                mapOf(R.id.jam_tanggal to 15f, R.id.jam_tanggal2 to 13f, R.id.clock_wib to besarJam, R.id.text_istiwa to besarJam,
                    R.id.label_wib to besarLabel, R.id.label_istiwa to besarLabel, R.id.label_lokasi to 10f))
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    companion object {
        /**
         * Pola TextClock "HH:mm 'WIS'" dengan zona diperkecil ([rasio] x
         * ukuran angka). Zona dikutip agar huruf seperti A (WITA) tidak
         * dibaca sebagai pola AM/PM; DateFormat hanya menghapus tanda kutip
         * sehingga span ukuran tetap menempel pada tulisan zona.
         */
        fun denganZona(fmt: String, zona: String, rasio: Float): CharSequence {
            val s = android.text.SpannableStringBuilder(fmt)
            val awal = s.length
            s.append(" '").append(zona.replace("'", "")).append("'")
            s.setSpan(android.text.style.RelativeSizeSpan(rasio), awal, s.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            return s
        }
    }
}
'''

# ======================= KOTLIN: Tanggal =======================
TANGGAL = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Tanggal Masehi & Hijriyah format angka dengan hari pasaran (16 Des 2026). */
class WidgetTanggalProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = java.util.Calendar.getInstance()
        val hs = DataHarian.hijriSekarang(widgetData, now)
        val libur = DataHarian.libur(widgetData, now)
        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_tanggal"))
            g.pasangLatar(context, views, R.id.widget_tanggal_root, false)
            views.setTextViewText(R.id.tgl_masehi, DataHarian.hariPasaran(now) + ", " + DataHarian.masehiAngka(now) + " M.")
            views.setTextViewText(R.id.tgl_hijri,
                if (hs != null) hs.first + ", " + hs.second + " H." else DataHarian.hijriahHariIni(widgetData, now))
            views.setTextColor(R.id.tgl_label, g.redup(0xA6))
            views.setTextColor(R.id.tgl_masehi, g.warnaUtama)
            views.setTextColor(R.id.tgl_hijri, g.aksen("@@EMAS_TUA@@", "#FFD97A"))
            views.setInt(R.id.tgl_garis, "setBackgroundColor", g.redup(0x40))
            // 18 Des 2026: nama hari libur nasional / cuti bersama hari ini.
            views.setTextViewText(R.id.tgl_libur, libur)
            views.setViewVisibility(R.id.tgl_libur, if (libur.isEmpty()) View.GONE else View.VISIBLE)
            views.setTextColor(R.id.tgl_libur, g.aksen("@@MERAH@@", "#FF8A80"))
            Gaya.buka(context, views, R.id.widget_tanggal_root)
            SkalaWidget.terapkan(views, appWidgetManager, widgetId, 250f, if (libur.isEmpty()) 110f else 130f,
                mapOf(R.id.tgl_label to 11f, R.id.tgl_masehi to 17f, R.id.tgl_hijri to 17f, R.id.tgl_libur to 12f))
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Shalat Berikutnya (kecil) =======================
RINGKAS = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import java.util.Locale

/**
 * Shalat Berikutnya (18 Des 2026): widget kecil 2x1 -- "Ashar 14:52 WIB" dan
 * hitung mundur. Bila dibesarkan (2x2) tampil juga tanggal & lokasi.
 * Waktu berikutnya dari 8 waktu (sama dengan chip di Jadwal Shalat).
 */
class WidgetRingkasProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = Calendar.getInstance()
        val b = DataHarian.titikBerikutnya(widgetData, now)
        val zonaDaerah = Gaya.zona(widgetData)
        val lokasi = Gaya.lokasi(widgetData)
        val selisihIstiwa = DataHarian.selisihIstiwaMenit(widgetData)
        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_ringkas"))
            g.pasangLatar(context, views, R.id.widget_ringkas_root, false)
            val istiwa = g.zonaJadwal == "istiwa"
            val labelZona = if (istiwa) "WIS" else zonaDaerah
            if (b != null) {
                val t = Calendar.getInstance().apply { timeInMillis = b.second }
                var jam = String.format(Locale.US, "%02d:%02d", t.get(Calendar.HOUR_OF_DAY), t.get(Calendar.MINUTE))
                if (istiwa) jam = DataHarian.geserJam(jam, selisihIstiwa)
                views.setTextViewText(R.id.ringkas_nama, b.first + " " + jam + " " + labelZona)
                views.setChronometer(R.id.ringkas_hitung, SystemClock.elapsedRealtime() + (b.second - System.currentTimeMillis()), "-%s", true)
                if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(R.id.ringkas_hitung, true)
            } else {
                views.setTextViewText(R.id.ringkas_nama, "Buka aplikasi AFLAK")
                views.setChronometer(R.id.ringkas_hitung, SystemClock.elapsedRealtime(), "--:--", false)
            }
            val libur = DataHarian.libur(widgetData, now)
            views.setTextViewText(R.id.ringkas_tanggal,
                DataHarian.hariPasaran(now) + ", " + now.get(Calendar.DAY_OF_MONTH) + " " +
                    DataHarian.namaBulan[now.get(Calendar.MONTH)].take(3) + (if (libur.isEmpty()) "" else " • Libur"))
            views.setTextViewText(R.id.ringkas_lokasi, lokasi)
            views.setTextColor(R.id.ringkas_nama, g.warnaUtama)
            views.setTextColor(R.id.ringkas_hitung, g.aksen("@@HIJAU@@", "#FFD97A"))
            views.setTextColor(R.id.ringkas_tanggal, g.redup(0xCC))
            views.setTextColor(R.id.ringkas_lokasi, g.redup(0x99))

            // Tinggi isi: nama 14sp + hitung 22sp (+ tanggal 11sp + lokasi 10sp bila muat).
            val (lebar, tinggi) = SkalaWidget.ukuran(appWidgetManager, widgetId)
            val fs = SkalaWidget.skalaHuruf()
            val dasarPendek = 24f + 14f * 1.3f + 22f * 1.18f
            val dasarTinggi = dasarPendek + 4f + 11f * 1.3f + 10f * 1.3f
            val panjang = tinggi <= 0 || tinggi >= dasarTinggi * fs * 0.95f
            val dasarH = if (panjang) dasarTinggi else dasarPendek
            val sk = if (lebar <= 0 || tinggi <= 0) 1f
                else minOf(lebar / (130f * fs), tinggi / (dasarH * fs)).coerceIn(0.6f, 2f)
            views.setViewVisibility(R.id.ringkas_tanggal, if (panjang) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.ringkas_lokasi, if (panjang && lokasi.isNotEmpty()) View.VISIBLE else View.GONE)
            Gaya.buka(context, views, R.id.widget_ringkas_root)
            SkalaWidget.terapkanS(views, sk,
                mapOf(R.id.ringkas_nama to 14f, R.id.ringkas_hitung to 22f, R.id.ringkas_tanggal to 11f, R.id.ringkas_lokasi to 10f))
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Jadwal Shalat 2 Kolom (gaya lama) =======================
DUA = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Jadwal Shalat 2 Kolom (18 Des 2026): susunan widget "Waktu Shalat" lama
 * (v1.0.56-59) -- shalat berikutnya + hitung mundur, tanggal, lalu jadwal 8
 * waktu dua kolom kanan-kiri. Bawaan latar putih (tidak ikut bawaan global).
 */
class WidgetDuaKolomProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val now = java.util.Calendar.getInstance()
        val jadwal = DataHarian.jadwalHariIni(widgetData, now)
        val idxBerikut = DataHarian.titikBerikutnya(widgetData, now)?.third ?: -1
        val nb = DataHarian.berikutnya(widgetData, now)
        val hm = DataHarian.hitungMundur(widgetData, now)
        val zona = Gaya.zona(widgetData)
        val lokasi = Gaya.lokasi(widgetData)

        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 100, ikutGlobal = false)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_dua"))
            g.pasangLatar(context, views, R.id.widget_dua_root, true)
            val utama = g.warnaUtama
            val redup = g.redup(0xB3)
            val aksen = g.aksen("@@HIJAU@@", "@@EMAS@@")

            views.setTextViewText(R.id.dua_lokasi, if (lokasi.isEmpty()) "Shalat berikutnya" else "Shalat berikutnya • " + lokasi)
            views.setTextViewText(R.id.dua_nama, when {
                nb == null -> "Buka aplikasi"
                nb.third -> nb.first + " (besok)"
                else -> nb.first
            })
            views.setTextViewText(R.id.dua_jam, if (nb == null) "" else nb.second + " " + zona)
            if (hm != null) {
                views.setTextViewText(R.id.dua_judul, hm.first)
                views.setChronometer(R.id.dua_hitung, SystemClock.elapsedRealtime() + (hm.second - System.currentTimeMillis()), null, true)
                if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(R.id.dua_hitung, true)
                views.setViewVisibility(R.id.dua_hitung, View.VISIBLE)
            } else {
                views.setTextViewText(R.id.dua_judul, "")
                views.setViewVisibility(R.id.dua_hitung, View.GONE)
            }
            val libur = DataHarian.libur(widgetData, now)
            views.setTextViewText(R.id.dua_tanggal, DataHarian.masehiPanjang(now) + " / " + DataHarian.hijriahHariIni(widgetData, now) +
                (if (libur.isEmpty()) "" else " • " + libur))

            views.setTextColor(R.id.dua_lokasi, redup)
            views.setTextColor(R.id.dua_nama, aksen)
            views.setTextColor(R.id.dua_jam, utama)
            views.setTextColor(R.id.dua_judul, redup)
            views.setTextColor(R.id.dua_hitung, utama)
            views.setTextColor(R.id.dua_tanggal, redup)

            // Tinggi isi (dp, skala 1): kepala ~78, tanggal ~18, daftar 4 baris ~4x20, footer ~14.
            val (lebar, tinggi) = SkalaWidget.ukuran(appWidgetManager, widgetId)
            val fs = SkalaWidget.skalaHuruf()
            val kepala = 24f + 10f * 1.3f + 22f * 1.3f + 15f * 1.3f
            val penuh = kepala + 4f + 11f * 1.3f + 4f + 4f * (12f * 1.2f + 6f) + 12f
            val tampilDaftar = tinggi <= 0 || tinggi >= (kepala + 4f * (12f * 1.2f + 6f)) * fs * 0.8f
            val tampilTanggal = tinggi <= 0 || tinggi >= (kepala + 18f) * fs * 0.8f
            views.setViewVisibility(R.id.dua_daftar, if (tampilDaftar && jadwal.isNotEmpty()) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.dua_tanggal, if (tampilTanggal) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_footer, if (tampilDaftar) View.VISIBLE else View.GONE)
            for (i in 0 until 8) {
                val rowId = context.resources.getIdentifier("dua_row_" + i, "id", context.packageName)
                val namaId = context.resources.getIdentifier("dua_nama_" + i, "id", context.packageName)
                val jamId = context.resources.getIdentifier("dua_jam_" + i, "id", context.packageName)
                if (i < jadwal.size) {
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(namaId, jadwal[i].first)
                    views.setTextViewText(jamId, jadwal[i].second)
                    val sorot = i == idxBerikut
                    views.setTextColor(namaId, if (sorot) aksen else utama)
                    views.setTextColor(jamId, if (sorot) aksen else utama)
                    views.setInt(rowId, "setBackgroundResource",
                        if (!sorot) android.R.color.transparent
                        else if (g.teksTerang) R.drawable.widget_row_highlight_g else R.drawable.widget_row_highlight)
                } else {
                    views.setViewVisibility(rowId, View.GONE)
                }
            }
            Gaya.buka(context, views, R.id.widget_dua_root)
            val dasarH = if (tampilDaftar) penuh else if (tampilTanggal) kepala + 22f else kepala
            SkalaWidget.terapkan(views, appWidgetManager, widgetId, 250f, dasarH,
                mapOf(R.id.dua_lokasi to 10f, R.id.dua_nama to 22f, R.id.dua_jam to 15f, R.id.dua_judul to 10f,
                    R.id.dua_hitung to 24f, R.id.dua_tanggal to 11f) +
                (0 until 8).flatMap { i -> listOf(
                    context.resources.getIdentifier("dua_nama_" + i, "id", context.packageName) to 12f,
                    context.resources.getIdentifier("dua_jam_" + i, "id", context.packageName) to 12f) })
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Kalender Bulan =======================
KALBLN = r'''package @@PKG@@

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Kalender bulan ini, gaya kalender cetak (Masehi besar, Hijriah kecil, pasaran). */
class WidgetKalenderBulanProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: android.os.Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        PenjadwalWidget.jadwalkan(context, widgetData)
        val cal = java.util.Calendar.getInstance()
        val kunciBulan = String.format(java.util.Locale.US, "kalbln_%04d%02d", cal.get(java.util.Calendar.YEAR), cal.get(java.util.Calendar.MONTH) + 1)
        val perBulan = (widgetData.getString(kunciBulan, "") ?: "").split("\u001F")
        val adaBulan = perBulan.size >= 5
        val sel = (if (adaBulan) perBulan[2] else (widgetData.getString("kalbln_sel", "") ?: "")).split(";")
        val hariIni = if (adaBulan) (perBulan[4].toIntOrNull() ?: 0) + cal.get(java.util.Calendar.DAY_OF_MONTH) - 1
            else (widgetData.getString("kalbln_hari_ini", "-1")?.toIntOrNull() ?: -1)
        val jumlahBaris = if (adaBulan) (perBulan[3].toIntOrNull() ?: 6) else (widgetData.getString("kalbln_baris", "6")?.toIntOrNull() ?: 6)
        val judulBulan = if (adaBulan) perBulan[0] else (widgetData.getString("kalbln_judul", "--") ?: "--")
        val subBulan = if (adaBulan) perBulan[1] else (widgetData.getString("kalbln_sub", "") ?: "")

        appWidgetIds.forEach { widgetId ->
            val g = Gaya(widgetData, widgetId, 0)
            val views = RemoteViews(context.packageName, g.layout(context, "widget_kalender_bulan"))
            g.pasangLatar(context, views, R.id.widget_kalbln_root, true)
            views.setTextViewText(R.id.kalbln_judul, judulBulan)
            views.setTextViewText(R.id.kalbln_sub, subBulan)
            views.setTextColor(R.id.kalbln_judul, if (g.teksTerang) g.warnaUtama else Color.parseColor("@@HIJAU@@"))
            views.setTextColor(R.id.kalbln_sub, g.aksen("@@EMAS_TUA@@", "@@EMAS@@"))
            for (r in 0 until 6) {
                val rowId = context.resources.getIdentifier("kal_row_" + r, "id", context.packageName)
                views.setViewVisibility(rowId, if (r < jumlahBaris) View.VISIBLE else View.GONE)
            }
            for (i in 0 until 42) {
                val id = context.resources.getIdentifier("kal_cell_" + i, "id", context.packageName)
                // Sel: "masehi,hijriah,jenis,pasaran" (jenis a=Ahad, j=Jumat, n=biasa)
                val bagian = if (i < sel.size) sel[i].split(",") else listOf("", "", "")
                if (bagian.size < 3 || bagian[0].isEmpty()) {
                    views.setTextViewText(id, "")
                    views.setInt(id, "setBackgroundResource", android.R.color.transparent)
                    continue
                }
                val warna = when (bagian[2]) {
                    "a" -> g.aksen("@@MERAH@@", "#FF8A80")
                    "j" -> g.aksen("@@HIJAU@@", "#8EE08E")
                    else -> if (g.teksTerang) g.warnaUtama else Color.parseColor("@@COKLAT@@")
                }
                val teks = SpannableStringBuilder()
                val awalH = teks.length
                teks.append(bagian[1])
                teks.setSpan(RelativeSizeSpan(0.55f), awalH, teks.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                teks.append("\n")
                val awalM = teks.length
                teks.append(bagian[0])
                teks.setSpan(StyleSpan(Typeface.BOLD), awalM, teks.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                val pasaran = bagian.getOrNull(3) ?: ""
                if (pasaran.isNotEmpty()) {
                    teks.append("\n")
                    val awalP = teks.length
                    teks.append(pasaran)
                    teks.setSpan(RelativeSizeSpan(0.45f), awalP, teks.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    teks.setSpan(ForegroundColorSpan(if (g.teksTerang) g.redup(0x99) else Color.parseColor("#8A8A8A")), awalP, teks.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
                views.setTextViewText(id, teks)
                views.setTextColor(id, warna)
                views.setInt(id, "setBackgroundResource", if (i == hariIni) R.drawable.widget_hari_ini else android.R.color.transparent)
            }
            Gaya.buka(context, views, R.id.widget_kalbln_root)
            SkalaWidget.terapkan(views, appWidgetManager, widgetId, 250f, 290f,
                mapOf(R.id.kalbln_judul to 15f, R.id.kalbln_sub to 10f) +
                (0 until 7).map { k -> context.resources.getIdentifier("kal_head_" + k, "id", context.packageName) to 9f } +
                (0 until 42).map { i -> context.resources.getIdentifier("kal_cell_" + i, "id", context.packageName) to 11f })
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
'''

# ======================= KOTLIN: Activity pengaturan widget =======================
ATUR = r'''package @@PKG@@

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * Pengaturan per widget (muncul saat widget dipasang; Android 12+ juga lewat
 * tekan lama widget -> Atur/Edit). Disimpan di data widget "w<id>_<kunci>".
 */
class WidgetAturActivity : Activity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private val warnaPilihan = listOf(
        "Bawaan" to "", "Putih" to "#FFFFFF", "Hijau" to "#B5E86F", "Oranye" to "#F4A27A", "Emas" to "#E8C547",
        "Biru" to "#9FD3F2", "Merah muda" to "#F5A3C0", "Hijau tua" to "@@HIJAU@@", "Hitam" to "#1B1C1A")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        widgetId = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        // Tombol kembali tetap memasang widget dengan pengaturan bawaan.
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) { finish(); return }

        val d = HomeWidgetPlugin.getData(this)
        val info = AppWidgetManager.getInstance(this).getAppWidgetInfo(widgetId)
        val kelas = info?.provider?.className ?: ""
        val jenisJam = kelas.endsWith("WidgetJamProvider")
        val jenisHitung = kelas.endsWith("WidgetHitungProvider")
        val jenisJadwal = kelas.endsWith("WidgetJadwalProvider") || kelas.endsWith("WidgetRingkasProvider")
        val jenisDua = kelas.endsWith("WidgetDuaKolomProvider")
        val opakBawaan = if (jenisDua) 100 else 0
        val g = Gaya(d, widgetId, opakBawaan, ikutGlobal = !jenisDua)
        fun simpanan(k: String): String? = d.getString("w" + widgetId + "_" + k, null)

        var latar = g.latar
        var opak = g.opak
        var warna = simpanan("warna") ?: ""
        var modeJam = g.jam
        var modeTanggal = g.tanggal
        var zonaJadwal = g.zonaJadwal

        val dp = resources.displayMetrics.density
        fun px(v: Int) = (v * dp).toInt()
        val isi = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(px(20), px(16), px(20), px(16)) }
        fun judul(t: String) = isi.addView(TextView(this).apply {
            text = t; textSize = 15f; setTypeface(typeface, android.graphics.Typeface.BOLD); setPadding(0, px(14), 0, px(4))
        })
        fun pilihan(opsi: List<Pair<String, String>>, aktif: String, ubah: (String) -> Unit) {
            val rg = RadioGroup(this).apply { orientation = if (opsi.any { it.first.length > 14 }) RadioGroup.VERTICAL else RadioGroup.HORIZONTAL }
            opsi.forEachIndexed { i, (label, kode) ->
                rg.addView(RadioButton(this).apply { id = View.generateViewId(); text = label; isChecked = kode == aktif
                    setOnCheckedChangeListener { _, cek -> if (cek) ubah(kode) } })
            }
            isi.addView(rg)
        }

        isi.addView(TextView(this).apply { text = "Atur Widget"; textSize = 20f; setTypeface(typeface, android.graphics.Typeface.BOLD) })
        isi.addView(TextView(this).apply {
            text = "Android 12 ke atas: tekan lama widget lalu pilih Atur/Edit untuk mengubah lagi."
            textSize = 12f; setTextColor(Color.GRAY)
        })

        if (jenisJam) {
            judul("Tampilan jam")
            pilihan(listOf("WIB + Istiwa'" to "keduanya", "Istiwa'" to "istiwa", "WIB" to "wib"), modeJam) { modeJam = it }
        }
        if (jenisJadwal) {
            judul("Jam & jadwal ditampilkan dalam")
            pilihan(listOf("Waktu daerah (WIB/WITA/WIT)" to "wib", "Istiwa' (WIS)" to "istiwa"), zonaJadwal) { zonaJadwal = it }
        }
        if (jenisJam || jenisHitung) {
            judul("Tanggal")
            pilihan(listOf("Masehi" to "masehi", "Hijriyah" to "hijriah", "Keduanya" to "keduanya"), modeTanggal) { modeTanggal = it }
        }
        judul("Latar")
        pilihan(listOf("Terang" to "terang", "Gelap" to "gelap"), latar) { latar = it }
        val labelTembus = TextView(this).apply { text = "Transparansi " + (100 - opak) + "%" }
        isi.addView(labelTembus)
        isi.addView(SeekBar(this).apply {
            max = 4; progress = (100 - opak + 12) / 25
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, p: Int, dariPengguna: Boolean) {
                    opak = 100 - p * 25; labelTembus.text = "Transparansi " + (p * 25) + "%"
                }
                override fun onStartTrackingTouch(s: SeekBar?) {}
                override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        })
        judul("Warna teks")
        isi.addView(TextView(this).apply {
            text = "Bawaan = gelap di latar terang, putih di latar gelap/transparan."
            textSize = 12f; setTextColor(Color.GRAY)
        })
        val tombolWarna = ArrayList<TextView>()
        fun tandai() = tombolWarna.forEachIndexed { i, t ->
            (t.background as GradientDrawable).setStroke(px(if (warnaPilihan[i].second == warna) 3 else 1),
                if (warnaPilihan[i].second == warna) Color.parseColor("#0D5C3A") else Color.LTGRAY)
        }
        var barisWarna: LinearLayout? = null
        warnaPilihan.forEachIndexed { i, (nama, hex) ->
            if (i % 5 == 0) { barisWarna = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }; isi.addView(barisWarna) }
            val t = TextView(this).apply {
                text = if (hex.isEmpty()) "A" else ""
                gravity = Gravity.CENTER
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(if (hex.isEmpty()) Color.WHITE else Color.parseColor(hex))
                }
                contentDescription = nama
                setOnClickListener { warna = hex; tandai() }
            }
            barisWarna?.addView(t, LinearLayout.LayoutParams(px(40), px(40)).apply { setMargins(px(4), px(6), px(8), px(2)) })
            tombolWarna.add(t)
        }
        tandai()

        isi.addView(Button(this).apply {
            text = "Simpan"
            setOnClickListener {
                d.edit()
                    .putString("w" + widgetId + "_latar", latar)
                    .putString("w" + widgetId + "_opak", opak.toString())
                    .putString("w" + widgetId + "_jam", modeJam)
                    .putString("w" + widgetId + "_tanggal", modeTanggal)
                    .putString("w" + widgetId + "_zona", zonaJadwal)
                    .apply { if (warna.isEmpty()) remove("w" + widgetId + "_warna") else putString("w" + widgetId + "_warna", warna) }
                    .apply()
                finish()
            }
        }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = px(18) })

        setContentView(ScrollView(this).apply { addView(isi) })
        setTitle("Atur Widget")
    }

    /** Disimpan atau ditutup (kembali): widget langsung digambar. */
    override fun onDestroy() {
        super.onDestroy()
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        val kelas = AppWidgetManager.getInstance(this).getAppWidgetInfo(widgetId)?.provider?.className ?: return
        val cls = PenjadwalWidget.semuaProvider.firstOrNull { it.name == kelas } ?: return
        PenjadwalWidget.perbarui(this, cls, intArrayOf(widgetId))
    }
}
'''

MAIN = r'''package @@PKG@@

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Pemutar adzan native (tool_android/adzan_android.py).
        AdzanKanal.pasang(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Menu "Pasang Widget": buka pengaturan widget tertentu (semua versi Android).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "falak/widget").setMethodCallHandler { call, result ->
            if (call.method == "atur") {
                val id = call.argument<Int>("id") ?: 0
                startActivity(android.content.Intent(this, WidgetAturActivity::class.java)
                    .putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_ID, id))
                result.success(true)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "falak/tampilan").setMethodCallHandler { call, result ->
            if (call.method == "rotasi") {
                val rot = try {
                    if (Build.VERSION.SDK_INT >= 30) (display?.rotation ?: 0)
                    else @Suppress("DEPRECATION") windowManager.defaultDisplay.rotation
                } catch (e: Exception) { 0 }
                result.success(rot)
            } else {
                result.notImplemented()
            }
        }
    }
}
'''

for nama, isi in (("WidgetUmum", UMUM), ("WidgetJadwalProvider", WAKTU), ("WidgetHitungProvider", HITUNG),
                  ("WidgetJamProvider", JAM), ("WidgetKalenderBulanProvider", KALBLN), ("WidgetTanggalProvider", TANGGAL),
                  ("WidgetRingkasProvider", RINGKAS), ("WidgetDuaKolomProvider", DUA), ("WidgetAturActivity", ATUR), ("MainActivity", MAIN)):
    tulis(KOTLIN / f"{nama}.kt", kt(isi))

# ======================= AndroidManifest =======================
manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
teks = manifest.read_text()


def receiver(provider, info_xml, label):
    return f'''        <receiver android:name=".{provider}" android:exported="false" android:label="{label}">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/{info_xml}" />
        </receiver>
'''


tambahan = (
    receiver("WidgetJadwalProvider", "widget_jadwal_info", "Jadwal Shalat") +
    receiver("WidgetHitungProvider", "widget_hitung_info", "Kalender &amp; Hitung Mundur") +
    receiver("WidgetJamProvider", "widget_jam_info", "Jam WIB &amp; Istiwa'") +
    receiver("WidgetKalenderBulanProvider", "widget_kalender_bulan_info", "Kalender Bulan") +
    receiver("WidgetTanggalProvider", "widget_tanggal_info", "Tanggal") +
    receiver("WidgetRingkasProvider", "widget_ringkas_info", "Shalat Berikutnya (kecil)") +
    receiver("WidgetDuaKolomProvider", "widget_dua_info", "Jadwal Shalat 2 Kolom") +
    '''        <activity android:name=".WidgetAturActivity" android:exported="true"
            android:label="Atur Widget"
            android:theme="@android:style/Theme.DeviceDefault.Light.Dialog">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_CONFIGURE" />
            </intent-filter>
        </activity>
        <receiver android:name=".WidgetKetukReceiver" android:exported="false" />
        <receiver android:name=".WidgetTickReceiver" android:exported="false">
            <intent-filter>
                <action android:name="com.lflirboyo.pencari_kecamatan.WIDGET_TICK" />
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.TIME_SET" />
                <action android:name="android.intent.action.TIMEZONE_CHANGED" />
                <action android:name="android.intent.action.DATE_CHANGED" />
            </intent-filter>
        </receiver>
'''
)
if "WidgetJadwalProvider" not in teks:
    teks = teks.replace("</application>", tambahan + "    </application>")
    manifest.write_text(teks)
    print("Receiver 4 widget + Activity pengaturan ditambahkan ke AndroidManifest.xml")
else:
    print("Receiver widget sudah ada, tidak ditambahkan ulang.")
print("Semua file widget Android berhasil dibuat.")
