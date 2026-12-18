"""Membuat gambar pratinjau (previewImage) 4 widget Android untuk daftar widget
launcher (15 Des 2026: 7 widget digabung jadi 4; gambar menyerupai tampilan asli).
Jalankan: python3 tool_widget_preview/buat_pratinjau.py  -> android_widget_preview/*.png
"""
import pathlib
from PIL import Image, ImageDraw, ImageFont

FONT_DIR = ["/home/claude/flutter/bin/cache/artifacts/material_fonts/",
            "/home/user/flutter/bin/cache/artifacts/material_fonts/"]
def font(berat, ukuran):
    nama = {"b": "Roboto-Bold.ttf", "m": "Roboto-Medium.ttf", "r": "Roboto-Regular.ttf"}[berat]
    for F in FONT_DIR:
        try:
            return ImageFont.truetype(F + nama, ukuran)
        except OSError:
            pass
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if berat == "b" else ""), ukuran)

HIJAU = (13, 92, 58); MERAH = (179, 38, 30); COKLAT = (59, 42, 42); GELAP = (27, 28, 26)
ABU = (110, 106, 100); EMAS_TUA = (138, 109, 0); EMAS = (212, 175, 55)
S = 3  # skala piksel per dp
OUT = pathlib.Path(__file__).resolve().parent.parent / "android_widget_preview"
OUT.mkdir(exist_ok=True)
for lama in OUT.glob("*.png"):
    lama.unlink()

def kanvas(w, h, latar="putih"):
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if latar == "putih":
        d.rounded_rectangle([0, 0, w * S - 1, h * S - 1], radius=18 * S, fill=(255, 255, 255, 250), outline=(13, 92, 58, 85), width=S)
    elif latar == "gelap":
        for y in range(h * S):
            t = y / (h * S)
            c = tuple(int(a + (b - a) * t) for a, b in zip((47, 74, 58), (30, 46, 38)))
            d.line([(0, y), (w * S, y)], fill=c + (255,))
        m = Image.new("L", im.size, 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, w * S - 1, h * S - 1], radius=18 * S, fill=255)
        im.putalpha(m)
        d = ImageDraw.Draw(im)
    return im, d

def teks(d, xy, s, f, warna, jangkar="la", bayang=False):
    if bayang:
        d.text((xy[0], xy[1] + S), s, font=f, fill=(0, 0, 0, 110), anchor=jangkar)
    d.text(xy, s, font=f, fill=warna, anchor=jangkar)

def footer(d, w, h):
    teks(d, (w * S - 12 * S, h * S - 8 * S), "Lajnah Falakiyah", font("r", 8 * S), (13, 92, 58, 140), "rs")

# 1. Jadwal Shalat (250x250, transparan): jam besar + zona, judul + chip
#    hitung mundur + roda gigi, lokasi, garis, daftar 8 waktu.
PUTIH = (255, 255, 255, 255); REDUP = (255, 255, 255, 190); KUNING = (255, 217, 122, 255)
putih = PUTIH
im, d = kanvas(250, 250, "gelap")
teks(d, (125 * S, 30 * S), "14:21", font("m", 40 * S), PUTIH, "mm", True)
teks(d, (125 * S, 54 * S), "WIB", font("r", 11 * S), REDUP, "mm", True)
logo = Image.open(OUT.parent / "assets" / "images" / "app_icon.png").convert("RGBA").resize((22 * S, 22 * S))
im.alpha_composite(logo, (14 * S, 64 * S))
teks(d, (42 * S, 75 * S), "Jadwal Shalat", font("b", 16 * S), PUTIH, "lm", True)
d.rounded_rectangle([150 * S, 65 * S, 214 * S, 85 * S], radius=10 * S, fill=(96, 120, 84, 255))
teks(d, (182 * S, 75 * S), "Ashar -00:31", font("m", 10 * S), KUNING, "mm")
gx, gy = 228, 75
d.ellipse([(gx - 7) * S, (gy - 7) * S, (gx + 7) * S, (gy + 7) * S], outline=REDUP, width=3 * S)
d.ellipse([(gx - 2) * S, (gy - 2) * S, (gx + 2) * S, (gy + 2) * S], fill=REDUP)
teks(d, (14 * S, 92 * S), "Mojoroto, Kota Kediri", font("r", 11 * S), REDUP, "la", True)
d.line([(14 * S, 110 * S), (236 * S, 110 * S)], fill=(255, 255, 255, 70), width=S)
jadwal = [("Imsak", "03:47"), ("Subuh", "03:57"), ("Terbit", "05:13"), ("Dhuha", "05:41"),
          ("Dzuhur", "11:28"), ("Ashar", "14:52"), ("Maghrib", "17:45"), ("Isya'", "18:59")]
for i, (n, j) in enumerate(jadwal):
    y = 118 + i * 16
    if n == "Ashar":
        d.rounded_rectangle([12 * S, (y - 3) * S, 238 * S, (y + 13) * S], radius=8 * S, fill=(78, 99, 88, 255))
    w = KUNING if n == "Ashar" else PUTIH
    teks(d, (22 * S, y * S), n, font("r", 12 * S), w, "la", True)
    teks(d, (228 * S, y * S), j + " WIB", font("b", 12 * S), w, "ra", True)
im.save(OUT / "widget_preview_waktu.png")

# 2. Jam WIB & Istiwa' (transparan): jam besar + zona di kanan, tanggal angka
im, d = kanvas(250, 110, "gelap")
for cx, j, z in ((66, "07:12", "WIB"), (184, "06:58", "WIS")):
    lj = d.textlength(j, font=font("b", 30 * S)); lz = d.textlength(z, font=font("b", 11 * S))
    x0 = cx * S - (lj + lz + 3 * S) / 2
    teks(d, (x0, 40 * S), j, font("b", 30 * S), PUTIH, "lm", True)
    teks(d, (x0 + lj + 3 * S, 50 * S), z, font("b", 11 * S), PUTIH, "ls", True)
teks(d, (125 * S, 70 * S), "Selasa Pon, 08/12/2026 M.", font("b", 14 * S), PUTIH, "ma", True)
teks(d, (125 * S, 89 * S), "Selasa Pon, 17/06/1448 H.", font("m", 12 * S), KUNING, "ma", True)
im.save(OUT / "widget_preview_jam.png")

# 4. Kalender bulan (250x250)
im, d = kanvas(250, 250, "gelap")
teks(d, (12 * S, 10 * S), "Desember 2026", font("b", 15 * S), (255, 255, 255), "la", True)
teks(d, (238 * S, 14 * S), "Jum. Akhir - Rajab 1448 H", font("b", 8 * S), EMAS, "ra", True)
hari = ["Ahad", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"]
lebar = 226 / 7
for k, h in enumerate(hari):
    x0 = 12 + k * lebar
    d.rounded_rectangle([(x0 + 1) * S, 32 * S, (x0 + lebar - 1) * S, 46 * S], radius=5 * S,
                        fill=MERAH if k == 0 else (HIJAU if k == 5 else COKLAT))
    teks(d, ((x0 + lebar / 2) * S, 39 * S), h, font("b", 8 * S), (255, 255, 255), "mm")
pas = ["Legi", "Pahing", "Pon", "Wage", "Kliwon"]
for t in range(1, 32):
    i = t + 1  # 1 Des 2026 = Selasa
    r, k = divmod(i, 7)
    x = 12 + k * lebar + lebar / 2
    y = 52 + r * 33
    if t == 8:
        d.rounded_rectangle([(x - lebar / 2 + 1) * S, (y - 1) * S, (x + lebar / 2 - 1) * S, (y + 31) * S],
                            radius=6 * S, fill=(84, 92, 62, 255), outline=EMAS, width=S)
    w = (255, 138, 128) if k == 0 else ((142, 224, 142) if k == 5 else (255, 255, 255))
    teks(d, (x * S, (y + 13) * S), str(t), font("b", 13 * S), w, "mm", True)
    teks(d, (x * S, (y + 26) * S), pas[(t + 4) % 5], font("r", 6 * S), (255, 255, 255, 153), "mm", True)
teks(d, (238 * S, 242 * S), "Lajnah Falakiyah", font("r", 8 * S), (255, 255, 255, 150), "rs")
im.save(OUT / "widget_preview_kalender_bulan.png")

# 3. Kalender besar + hitung mundur waktu shalat (transparan)
im, d = kanvas(250, 180, "gelap")
teks(d, (88 * S, 40 * S), "8", font("m", 62 * S), putih, "rm", True)
teks(d, (98 * S, 14 * S), "Selasa Pon", font("b", 19 * S), putih, "la", True)
teks(d, (98 * S, 36 * S), "Desember 2026", font("m", 15 * S), putih, "la", True)
teks(d, (98 * S, 55 * S), "17 Jumadil Akhir 1448 H", font("m", 13 * S), putih, "la", True)
teks(d, (125 * S, 84 * S), "Waktu Dzuhur habis dalam", font("m", 12 * S), (255, 255, 255, 220), "ma", True)
teks(d, (125 * S, 128 * S), "01:23:45", font("m", 42 * S), putih, "mm", True)
teks(d, (125 * S, 158 * S), "Ashar 15:02 WIB \u2022 Mojoroto", font("r", 11 * S), (255, 255, 255, 200), "ma", True)
im.save(OUT / "widget_preview_hitung.png")

# 5. Tanggal (transparan)
im, d = kanvas(250, 110, "gelap")
teks(d, (16 * S, 22 * S), "T a n g g a l", font("r", 11 * S), (255, 255, 255, 165), "la", True)
teks(d, (16 * S, 40 * S), "Selasa Pon, 08/12/2026 M.", font("r", 17 * S), PUTIH, "la", True)
d.line([(16 * S, 66 * S), (234 * S, 66 * S)], fill=(255, 255, 255, 70), width=S)
teks(d, (16 * S, 74 * S), "Selasa Pon, 17/06/1448 H.", font("r", 17 * S), KUNING, "la", True)
im.save(OUT / "widget_preview_tanggal.png")

# 6. Shalat Berikutnya kecil (2x1, transparan) -- 18 Des 2026
im, d = kanvas(130, 64, "gelap")
teks(d, (65 * S, 20 * S), "Ashar 14:52 WIB", font("b", 13 * S), PUTIH, "mm", True)
teks(d, (65 * S, 42 * S), "-00:31:10", font("m", 22 * S), KUNING, "mm", True)
im.save(OUT / "widget_preview_ringkas.png")

# 7. Jadwal Shalat 2 Kolom (gaya lama v1.0.56-59, latar putih) -- 18 Des 2026
im, d = kanvas(250, 190)
teks(d, (12 * S, 10 * S), "Shalat berikutnya \u2022 Mojoroto", font("r", 9 * S), ABU)
teks(d, (12 * S, 25 * S), "Ashar", font("b", 22 * S), HIJAU)
teks(d, (12 * S, 52 * S), "14:52 WIB", font("b", 15 * S), GELAP)
teks(d, (238 * S, 12 * S), "Dzuhur habis dalam", font("r", 9 * S), ABU, "ra")
teks(d, (238 * S, 28 * S), "01:23:45", font("m", 24 * S), GELAP, "ra")
teks(d, (12 * S, 72 * S), "Selasa Pon, 8 Desember 2026 / 17 Jumadil Akhir 1448 H", font("r", 9 * S), ABU)
jadwal = [("Imsak", "03:47"), ("Subuh", "03:57"), ("Terbit", "05:13"), ("Dhuha", "05:41"),
          ("Dzuhur", "11:28"), ("Ashar", "14:52"), ("Maghrib", "17:45"), ("Isya'", "18:59")]
for i, (n, j) in enumerate(jadwal):
    kol, bar = divmod(i, 4)
    x0 = 12 + kol * 116
    y = 90 + bar * 21
    if n == "Ashar":
        d.rounded_rectangle([(x0 - 4) * S, (y - 3) * S, (x0 + 110) * S, (y + 15) * S], radius=8 * S, fill=(224, 236, 229))
    w = HIJAU if n == "Ashar" else GELAP
    teks(d, (x0 * S, y * S), n, font("r", 12 * S), w)
    teks(d, ((x0 + 104) * S, y * S), j, font("b", 12 * S), w, "ra")
footer(d, 250, 190)
im.save(OUT / "widget_preview_dua.png")
print("ok", sorted(p.name for p in OUT.glob("*.png")))
# Salinan untuk menu "Pasang Widget" di dalam aplikasi (assets/images/).
import shutil
for png in OUT.glob("*.png"):
    shutil.copy(png, OUT.parent / "assets" / "images" / png.name)
