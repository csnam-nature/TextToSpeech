"""앱 아이콘 그리기: 청록 바탕에 흰 말풍선(글 줄 세 개)과 소리 물결.

다시 만들기(저장소 맨 위에서): python3 app/tool/make_icon.py
Pillow가 필요합니다(pip install pillow). 결과 PNG는 저장소에 들어 있어 평소에는 필요 없습니다.
"""
import json
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(HERE)
TEAL = (0, 121, 107)      # 바탕
LINE = (0, 121, 107)      # 말풍선 안 글 줄
WHITE = (255, 255, 255)
S = 1024                  # 그릴 때 크기(나중에 줄임)


def mark(draw, box):
    """box(x0, y0, x1, y1) 안에 말풍선과 소리 물결을 그림."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    # 말풍선
    bx0, by0 = x0 + w * 0.02, y0 + h * 0.12
    bx1, by1 = x0 + w * 0.66, y0 + h * 0.70
    r = w * 0.09
    draw.rounded_rectangle((bx0, by0, bx1, by1), radius=r, fill=WHITE)
    draw.polygon([(bx0 + w * 0.12, by1 - 2), (bx0 + w * 0.30, by1 - 2),
                  (bx0 + w * 0.08, y0 + h * 0.90)], fill=WHITE)
    # 글 줄 세 개
    lw = h * 0.06
    for k, frac in enumerate((0.80, 0.80, 0.52)):
        ly = by0 + (by1 - by0) * (0.27 + 0.23 * k)
        lx0 = bx0 + w * 0.09
        lx1 = lx0 + (bx1 - bx0 - w * 0.18) * frac
        draw.rounded_rectangle((lx0, ly - lw / 2, lx1, ly + lw / 2),
                               radius=lw / 2, fill=LINE)
    # 소리 물결
    cx, cy = x0 + w * 0.66, y0 + h * 0.41
    for k, rad in enumerate((0.13, 0.23, 0.33)):
        rr = w * rad
        draw.arc((cx - rr, cy - rr, cx + rr, cy + rr), start=-45, end=45,
                 fill=WHITE, width=int(w * 0.055))


def square(rounded):
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if rounded:
        d.rounded_rectangle((0, 0, S - 1, S - 1), radius=S * 0.22, fill=TEAL)
    else:
        d.rectangle((0, 0, S, S), fill=TEAL)
    mark(d, (S * 0.18, S * 0.18, S * 0.86, S * 0.86))
    return img


def foreground():
    """안드로이드 8 이상 적응형 아이콘 앞쪽(108dp 중 가운데 66dp 안에 그림)."""
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = S * 0.25
    mark(d, (m, m, S - m, S - m))
    return img


def save(img, path, size, alpha=True):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out = img.resize((size, size), Image.LANCZOS)
    if not alpha:
        bg = Image.new('RGB', out.size, TEAL)
        bg.paste(out, mask=out.split()[3])
        out = bg
    out.save(path, optimize=True)


def main():
    res = os.path.join(APP, 'android', 'app', 'src', 'main', 'res')
    legacy, fg = square(True), foreground()
    for name, dp in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2),
                     ('xxhdpi', 3), ('xxxhdpi', 4)):
        save(legacy, os.path.join(res, f'mipmap-{name}', 'ic_launcher.png'),
             int(48 * dp))
        save(fg, os.path.join(res, f'mipmap-{name}', 'ic_launcher_foreground.png'),
             int(108 * dp))
    os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
    with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@color/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
                '</adaptive-icon>\n')
    with open(os.path.join(res, 'values', 'ic_launcher_background.xml'), 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                '    <color name="ic_launcher_background">#%02X%02X%02X</color>\n'
                '</resources>\n' % TEAL)

    # iOS: 투명 없는 정사각형(모서리는 iOS가 깎음)
    ios = os.path.join(APP, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
    full = square(False)
    with open(os.path.join(ios, 'Contents.json')) as f:
        images = json.load(f)['images']
    for im in images:
        size = float(im['size'].split('x')[0]) * int(im['scale'][0])
        save(full, os.path.join(ios, im['filename']), int(round(size)), alpha=False)

    # 웹(PC 확인용)
    web = os.path.join(APP, 'web')
    save(full, os.path.join(web, 'favicon.png'), 32, alpha=False)
    for n in (192, 512):
        save(full, os.path.join(web, 'icons', f'Icon-{n}.png'), n, alpha=False)
        save(fg, os.path.join(web, 'icons', f'Icon-maskable-{n}.png'), n)
    print('아이콘을 만들었습니다.')


if __name__ == '__main__':
    main()
