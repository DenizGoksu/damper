"""App Store görselleri (6,9 inç, 1320x2868): python3 docs/appstore-gorseller/uret.py
Kaynak ekran görüntüleri docs/appstore-gorseller/kaynak/ (iPhone 17 Pro Max simülatörü).
Yeniden çekmek için: uygulamayı simülatöre kur, saati 9:41 yap
(xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100),
sonra -baslangicSekmesi 0/1/2 ve Dene için -onizlemeMetni "…" ile aç."""
import os
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs/appstore-gorseller")
S = os.path.join(OUT, "kaynak")
FONTS = os.path.join(ROOT, "ios/App/Fonts")
NAVY = (11, 20, 36); AMBER = (255, 176, 32); WHITE = (236, 240, 247); MUTED = (150, 163, 184)
bold = lambda n: ImageFont.truetype(f"{FONTS}/BricolageGrotesque-ExtraBold.ttf", n)
semi = lambda n: ImageFont.truetype(f"{FONTS}/BricolageGrotesque-Bold.ttf", n)


def rounded(img, r):
    m = Image.new("L", img.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, *img.size], r, fill=255)
    out = Image.new("RGBA", img.size); out.paste(img, (0, 0), m); return out


def wrap(draw, text, font, width):
    lines, cur = [], ""
    for w in text.split():
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= width: cur = t
        else: lines.append(cur); cur = w
    return lines + [cur]


def shot(src, title, accent, sub, name):
    W, H = 1320, 2868
    c = Image.new("RGB", (W, H), NAVY); d = ImageDraw.Draw(c)
    f = bold(104); y = 170
    for line in wrap(d, title, f, W - 180):
        x = 90
        for word in line.split():
            d.text((x, y), word, font=f, fill=AMBER if word in accent else WHITE)
            x += d.textlength(word + " ", font=f)
        y += 122
    for line in wrap(d, sub, semi(50), W - 180):
        d.text((90, y + 20), line, font=semi(50), fill=MUTED); y += 66
    img = Image.open(f"{S}/{src}").convert("RGB")
    top = y + 90
    w = W - 200; h = int(img.height * w / img.width)
    img = rounded(img.resize((w, h), Image.LANCZOS), 90)
    frame = Image.new("RGBA", (w + 24, h + 24))
    ImageDraw.Draw(frame).rounded_rectangle([0, 0, w + 23, h + 23], 100, fill=(38, 52, 78))
    c.paste(frame, ((W - w - 24) // 2, top - 12), frame); c.paste(img, ((W - w) // 2, top), img)
    c.save(f"{OUT}/{name}.png")


shot("ekran1.png", "Bahis ve dolandırıcılık SMS'leri sessizce İstenmeyen'e.", {"İstenmeyen'e."},
     "Kargon, bankan ve tanıdıkların her zamanki gibi gelir.", "1-istenmeyen")
shot("ekran2.png", "Yeni bahis siteleri de takılır.", {"takılır."},
     "Kurallar ve telefonda çalışan akıllı filtre birlikte karar verir.", "2-bahis")
shot("ekran3.png", "Sahte kargo linkini fark eder.", {"fark", "eder."},
     "Mesaj gerçeğinin birebir kopyası olsa bile.", "3-dolandiricilik")
shot("ekran4.png", "Kurallar senin elinde.", {"senin", "elinde."},
     "Kendi kelimelerin, 0850 ve yurt dışı numaraları. Mesajların telefonundan çıkmaz.", "4-kurallar")
