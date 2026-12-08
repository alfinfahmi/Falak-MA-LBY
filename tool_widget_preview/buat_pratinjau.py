"""Membuat gambar pratinjau (previewImage) 6 widget Android untuk daftar widget
launcher yang belum mendukung previewLayout (Android < 12 / sebagian launcher).
Jalankan: python3 tool_widget_preview/buat_pratinjau.py  -> android_widget_preview/*.png
"""
import pathlib
from PIL import Image, ImageDraw, ImageFont

F = "/home/claude/flutter/bin/cache/artifacts/material_fonts/"
def font(berat, ukuran):
    nama = {"b": "Roboto-Bold.ttf", "m": "Roboto-Medium.ttf", "r": "Roboto-Regular.ttf"}[berat]
    try:
        return ImageFont.truetype(F + nama, ukuran)
    except OSError:
        return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if berat == "b" else ""), ukuran)

HIJAU = (13, 92, 58); MERAH = (179, 38, 30); COKLAT = (59, 42, 42); GELAP = (27, 28, 26)
ABU = (110, 106, 100); EMAS_TUA = (138, 109, 0); EMAS = (212, 175, 55)
S = 3  # skala piksel per dp
OUT = pathlib.Path(__file__).resolve().parent.parent / "android_widget_preview"
OUT.mkdir(exist_ok=True)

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

# 1. Waktu shalat berikutnya (110x60 -> 2x1)
im, d = kanvas(150, 75)
teks(d, (12 * S, 10 * S), "Shalat berikutnya • Mojoroto", font("r", 9 * S), ABU)
teks(d, (12 * S, 24 * S), "Ashar", font("b", 20 * S), HIJAU)
teks(d, (12 * S, 48 * S), "15:02 WIB", font("b", 17 * S), GELAP)
im.save(OUT / "widget_preview_shalat.png")

# 2. Jam WIB & Istiwa' (transparan, pratinjau di latar gelap)
im, d = kanvas(250, 110, "gelap")
putih = (255, 255, 255, 255)
teks(d, (125 * S, 12 * S), "Selasa Pon, 8 Desember", font("m", 14 * S), putih, "ma", True)
teks(d, (66 * S, 58 * S), "07:12", font("m", 38 * S), putih, "mm", True)
teks(d, (184 * S, 58 * S), "06:58", font("m", 38 * S), putih, "mm", True)
teks(d, (66 * S, 82 * S), "WIB", font("m", 11 * S), (255, 255, 255, 220), "ma", True)
teks(d, (184 * S, 82 * S), "WIS", font("m", 11 * S), (255, 255, 255, 220), "ma", True)
teks(d, (125 * S, 98 * S), "Mojoroto", font("r", 10 * S), (255, 255, 255, 200), "ma", True)
im.save(OUT / "widget_preview_jam.png")

# 3. Tanggal hari ini (180x60)
im, d = kanvas(225, 80)
d.rounded_rectangle([10 * S, 10 * S, 70 * S, 70 * S], radius=6 * S, fill=COKLAT)
teks(d, (40 * S, 16 * S), "Selasa", font("b", 11 * S), (255, 255, 255), "ma")
teks(d, (40 * S, 50 * S), "8", font("b", 28 * S), (255, 255, 255), "mm")
teks(d, (80 * S, 14 * S), "Desember 2026", font("b", 12 * S), GELAP)
teks(d, (80 * S, 32 * S), "17 Jumadil Akhir 1448 H", font("r", 10 * S), HIJAU)
teks(d, (80 * S, 50 * S), "Pon", font("b", 10 * S), EMAS_TUA)
im.save(OUT / "widget_preview_kalender.png")

# 4. Jadwal shalat (180x180)
im, d = kanvas(180, 190)
teks(d, (12 * S, 10 * S), "Mojoroto (WIB)", font("b", 13 * S), GELAP)
teks(d, (12 * S, 27 * S), "Selasa, 8 Des 2026 / 17 Jumadil Akhir", font("r", 8 * S), ABU)
jadwal = [("Imsak", "03:47"), ("Subuh", "03:57"), ("Terbit", "05:13"), ("Dhuha", "05:41"),
          ("Dzuhur", "11:28"), ("Ashar", "14:52"), ("Maghrib", "17:45"), ("Isya'", "18:59")]
for i, (n, j) in enumerate(jadwal):
    y = 42 + i * 17
    if n == "Ashar":
        d.rounded_rectangle([8 * S, (y - 2) * S, 172 * S, (y + 14) * S], radius=6 * S, fill=(224, 236, 229))
    w = HIJAU if n == "Ashar" else GELAP
    teks(d, (14 * S, y * S), n, font("m", 11 * S), w)
    teks(d, (166 * S, y * S), j, font("b", 11 * S), w, "ra")
im.save(OUT / "widget_preview_jadwal.png")

# 5. Kalender bulan (250x250)
im, d = kanvas(250, 250)
teks(d, (12 * S, 10 * S), "Desember 2026", font("b", 15 * S), HIJAU)
teks(d, (238 * S, 14 * S), "Jumadil Akhir - Rajab 1448 H", font("r", 8 * S), ABU, "ra")
hari = ["Ahad", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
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
                            radius=6 * S, fill=(247, 238, 207), outline=EMAS, width=S)
    w = MERAH if k == 0 else (HIJAU if k == 5 else COKLAT)
    teks(d, (x * S, (y + 13) * S), str(t), font("b", 13 * S), w, "mm")
    teks(d, (x * S, (y + 26) * S), pas[(t + 0) % 5], font("r", 6 * S), (138, 138, 138), "mm")
im.save(OUT / "widget_preview_kalender_bulan.png")

# 6. Jam Istiwa' transparan
im, d = kanvas(250, 110, "gelap")
teks(d, (125 * S, 10 * S), "Selasa Pon, 8 Desember", font("m", 14 * S), putih, "ma", True)
teks(d, (125 * S, 58 * S), "11:47", font("m", 56 * S), putih, "mm", True)
teks(d, (125 * S, 90 * S), "WAKTU ISTIWA'", font("m", 11 * S), (255, 255, 255, 220), "ma", True)
im.save(OUT / "widget_preview_istiwa.png")
print("ok", sorted(p.name for p in OUT.glob("*.png")))
