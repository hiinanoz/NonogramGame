#!/usr/bin/env python3
"""Ham App Store ekran görüntülerini başlıklı mağaza görsellerine dönüştürür.

Kullanım:  python3 Tools/frame_screenshots.py <fastlane/screenshots klasörü>

Her <dil>/<sıra>_<ad>.png için: sıcak renkli zemin, üstte o dilde kısa bir başlık,
altında yuvarlatılmış köşeli ve gölgeli ekran görüntüsü. Görsel aynı boyutta kalır
(6,9" için 1320×2868) ve dosyanın üzerine yazılır. Pillow gerekir.

Yazı tipleri macOS'tan alınır (SF Pro Rounded, Hiragino, Apple SD Gothic Neo); başka
sistemde denemek için CATGRID_FONT=<yol> ile tek bir yazı tipi verilebilir.
"""
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

# Sıra: 01 ana sayfa, 02 Kedi Taşları, 03 Yavru Birleştir, 04 Yumak Patlat, 05 Kedi Şifresi, 06 Yumak Taksi,
# 07 Pati Kolonisi, 08 Kedi Bulmaca oyunu, 09 nonogram, 10 koleksiyon (App Store en fazla 10 görüntü alır).
# Yalnızca herkesin oynayarak ulaştığı ekranlar; Premium'a özel içerik gösterilmez.
CAPTIONS = {
    "en-US": [
        "11 cozy cat games\nin one app",
        "NEW! Cat Tiles:\nmatch three cats,\nclear the stack",
        "NEW! Kitten Merge:\nmerge kittens into\nbigger breeds",
        "NEW! Yarn Popper:\npop the yarn,\nrescue the kittens",
        "NEW! Cat Code:\nwhich cat hides\nin which box?",
        "NEW! Yarn Taxi:\nsend the yarn home\nby color",
        "NEW! Paw Colony:\nwin the town back\nfrom the mice",
        "Cat Puzzle:\none cat per color,\nrow and column",
        "Picture logic puzzles\nwith 26 cat breeds",
        "Collect a card\nfor every breed",
    ],
    "tr": [
        "Tek uygulamada\n11 sevimli kedi oyunu",
        "YENİ! Kedi Taşları:\nüç kediyi eşleştir,\ntaşları temizle",
        "YENİ! Yavru Birleştir:\nyavruları birleştir,\nbüyük kedilere ulaş",
        "YENİ! Yumak Patlat:\nyumakları patlat,\nyavruları kurtar",
        "YENİ! Kedi Şifresi:\nhangi kutuda\nhangi kedi var?",
        "YENİ! Yumak Taksi:\nyumakları renklerine\ngöre taşı",
        "YENİ! Pati Kolonisi:\nmahalleyi farelerden\ngeri al",
        "Kedi Bulmaca:\nher renge, satıra ve\nsütuna bir kedi",
        "26 kedi türüyle\nresimli mantık\nbulmacaları",
        "Her türün kartını\nkoleksiyonuna ekle",
    ],
    "de-DE": [
        "11 gemütliche\nKatzenspiele\nin einer App",
        "NEU! Katzensteine:\ndrei Katzen finden,\nden Stapel räumen",
        "NEU! Kätzchen-Fusion:\nKätzchen zu größeren\nRassen verschmelzen",
        "NEU! Wollknaller:\nWolle platzen lassen,\nKätzchen retten",
        "NEU! Katzencode:\nwelche Katze steckt\nin welcher Kiste?",
        "NEU! Woll-Taxi:\nWolle nach Farben\nheimfahren",
        "NEU! Pfotenkolonie:\nhol die Stadt von\nden Mäusen zurück",
        "Katzenrätsel:\neine Katze pro Farbe,\nZeile und Spalte",
        "Bilderrätsel mit\n26 Katzenrassen",
        "Sammle eine Karte\nfür jede Rasse",
    ],
    "fr-FR": [
        "11 jeux de chats\ndouillets\ndans une appli",
        "NOUVEAU ! Tuiles Chats :\ntrois chats pareils,\nvide la pile",
        "NOUVEAU ! Fusion\nde chatons : vers des\nraces plus grandes",
        "NOUVEAU ! Pelotes\nÉclatées : sauve\nles chatons",
        "NOUVEAU ! Code Chat :\nquel chat se cache\ndans quelle boîte ?",
        "NOUVEAU ! Taxi Pelote :\nramène les pelotes\npar couleur",
        "NOUVEAU ! Colonie\ndes Pattes : reprends\nla ville aux souris",
        "Puzzle Chat :\nun chat par couleur,\nligne et colonne",
        "Grilles logiques\navec 26 races de chats",
        "Une carte\npour chaque race",
    ],
    "es-ES": [
        "11 juegos de gatos\nen una sola app",
        "¡NUEVO! Fichas Gatunas:\njunta tres gatos,\nlimpia la pila",
        "¡NUEVO! Fusión de\ngatitos: hacia razas\nmás grandes",
        "¡NUEVO! Ovillos\nExplosivos: rescata\na los gatitos",
        "¡NUEVO! Código Gatuno:\n¿qué gato hay\nen cada caja?",
        "¡NUEVO! Taxi Ovillo:\nlleva los ovillos\npor colores",
        "¡NUEVO! Colonia de\nPatitas: recupera el\npueblo de los ratones",
        "Puzle Gatuno:\nun gato por color,\nfila y columna",
        "Puzles lógicos con\n26 razas de gatos",
        "Una carta para\ncada raza",
    ],
    "pt-BR": [
        "11 jogos de gatos\nem um só app",
        "NOVO! Peças de Gato:\njunte três gatos,\nlimpe a pilha",
        "NOVO! Fusão de\nGatinhos: chegue a\nraças maiores",
        "NOVO! Estoura Novelos:\nestoure e resgate\nos gatinhos",
        "NOVO! Código Felino:\nqual gato está\nem cada caixa?",
        "NOVO! Táxi Novelo:\nleve os novelos\npor cor",
        "NOVO! Colônia das\nPatinhas: retome a\ncidade dos ratos",
        "Quebra-Gato:\num gato por cor,\nlinha e coluna",
        "Desafios lógicos com\n26 raças de gatos",
        "Uma carta para\ncada raça",
    ],
    "ja": [
        "11の癒し猫ゲームが\nひとつに",
        "新登場！ネコタイル\n同じネコを3枚そろえて\n全部消そう",
        "新登場！子猫マージ：\n合体させて\n大きな猫へ",
        "新登場！毛糸ポッパー：\n毛糸を割って\n子猫を助けよう",
        "新登場！ネコ暗号：\nどの箱に\nどのネコ？",
        "新登場！毛糸タクシー：\n色ごとに毛糸を\n送り届けよう",
        "新登場！肉球コロニー：\nネズミから町を\n取り戻そう",
        "ねこパズル：\n色・行・列に\n猫を1匹ずつ",
        "26の猫種の\nイラストロジック",
        "猫種ごとの\nカードを集めよう",
    ],
    "ko": [
        "귀여운 고양이 게임\n11가지를 한 앱에서",
        "새 게임! 고양이 타일\n같은 고양이 3개로\n타일을 모두 없애요",
        "새 게임! 아기 고양이\n합치기: 합쳐서\n더 큰 고양이로",
        "새 게임! 털실 팡팡:\n털실을 터뜨려\n아기 고양이 구출",
        "새 게임! 고양이 암호:\n어느 상자에\n어떤 고양이가?",
        "새 게임! 털실 택시:\n색깔별로 털실을\n태워 보내요",
        "새 게임! 발바닥 마을:\n생쥐에게서 마을을\n되찾아요",
        "고양이 퍼즐:\n색, 행, 열마다\n고양이 한 마리",
        "26가지 품종의\n그림 로직 퍼즐",
        "품종마다\n카드를 모아요",
    ],
}

TOP = (255, 226, 214)
BOTTOM = (253, 244, 236)
INK = (74, 59, 53)
ACCENT = (232, 134, 128)

MAC_LATIN = "/System/Library/Fonts/SFNSRounded.ttf"
MAC_FONTS = {
    "ja": ["/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc", "/System/Library/Fonts/Hiragino Sans GB.ttc"],
    "ko": ["/System/Library/Fonts/AppleSDGothicNeo.ttc"],
}


def load_font(locale, size):
    override = os.environ.get("CATGRID_FONT")
    if override:
        return ImageFont.truetype(override, size)
    for path in MAC_FONTS.get(locale, []):
        if Path(path).exists():
            return bold_face(path, size)
    font = ImageFont.truetype(MAC_LATIN, size)
    try:
        font.set_variation_by_axes([700])  # wght
    except (OSError, ValueError):
        pass
    return font


def bold_face(path, size):
    """.ttc içinden kalın yüzü seçer (Apple SD Gothic Neo'da Bold, Hiragino W7 zaten kalın)."""
    best = None
    for index in range(20):
        try:
            face = ImageFont.truetype(path, size, index=index)
        except OSError:
            break
        style = face.getname()[1].lower()
        if style in ("bold", "w7"):
            return face
        best = best or face
    return best


def gradient(size):
    width, height = size
    column = Image.new("RGB", (1, height))
    for y in range(height):
        t = y / (height - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return column.resize(size)


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return mask


def frame(shot_path, caption, locale):
    shot = Image.open(shot_path).convert("RGB")
    width, height = shot.size
    canvas = gradient((width, height))
    draw = ImageDraw.Draw(canvas)
    unit = width / 1320

    # Başlık: iki-üç satır, sığmazsa küçülür
    caption_box = (round(70 * unit), round(110 * unit), width - round(70 * unit), round(585 * unit))
    size = round(118 * unit)
    while True:
        font = load_font(locale, size)
        bbox = draw.multiline_textbbox((0, 0), caption, font=font, align="center", spacing=round(size * 0.22))
        fits = bbox[2] - bbox[0] <= caption_box[2] - caption_box[0] and bbox[3] - bbox[1] <= caption_box[3] - caption_box[1]
        if fits or size <= 60:
            break
        size -= 4
    text_w, text_h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (width - text_w) / 2 - bbox[0]
    y = caption_box[1] + (caption_box[3] - caption_box[1] - text_h) / 2 - bbox[1]
    draw.multiline_text((x, y), caption, font=font, fill=INK, align="center", spacing=round(size * 0.22))

    # Başlığın altında küçük mercan çizgi
    bar_w, bar_h = round(120 * unit), round(14 * unit)
    bar_y = round(y + bbox[3] + 44 * unit)
    draw.rounded_rectangle([(width - bar_w) / 2, bar_y, (width + bar_w) / 2, bar_y + bar_h], radius=bar_h / 2, fill=ACCENT)

    # Ekran görüntüsü: küçültülmüş, yuvarlak köşeli, beyaz kenarlı ve gölgeli
    scale = 0.74
    inner = shot.resize((round(width * scale), round(height * scale)), Image.LANCZOS)
    border = round(14 * unit)
    radius = round(84 * unit)
    framed_size = (inner.width + 2 * border, inner.height + 2 * border)
    left = (width - framed_size[0]) // 2
    top = height - framed_size[1] - round(60 * unit)

    shadow = Image.new("L", (width, height), 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [left, top + round(24 * unit), left + framed_size[0], top + framed_size[1] + round(24 * unit)],
        radius=radius + border, fill=90)
    shadow = shadow.filter(ImageFilter.GaussianBlur(round(40 * unit)))
    canvas.paste(Image.new("RGB", (width, height), (120, 80, 60)), (0, 0), shadow)

    canvas.paste(Image.new("RGB", framed_size, (255, 255, 255)), (left, top), rounded_mask(framed_size, radius + border))
    canvas.paste(inner, (left + border, top + border), rounded_mask(inner.size, radius))
    canvas.save(shot_path, "PNG")


def main(root):
    root = Path(root)
    total = 0
    for locale, captions in CAPTIONS.items():
        folder = root / locale
        if not folder.is_dir():
            print(f"{locale}: klasör yok, atlandı")
            continue
        shots = sorted(folder.glob("*.png"))
        if len(shots) != len(captions):
            # Test o dilde yarıda kaldıysa iş akışı sonradan durur; teşhis için diğerleri işlenir
            print(f"✗ {locale}: {len(shots)} görüntü var, {len(captions)} başlık bekleniyordu")
            continue
        for shot, caption in zip(shots, captions):
            frame(shot, caption, locale)
            total += 1
    print(f"{total} görüntü başlıklandı")


if __name__ == "__main__":
    main(sys.argv[1])
