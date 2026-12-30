# Draws the app's own stickers: a flat shape with a white die-cut border.
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1]
S = 4  # drawn large, then scaled down for smooth edges
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
RED, BLUE, GREEN = (229, 57, 53), (30, 136, 229), (67, 160, 71)
YELLOW, ORANGE, PURPLE = (253, 196, 30), (251, 140, 0), (142, 68, 173)
DARK, WHITE = (45, 45, 55), (255, 255, 255)


def sticker(name, width, height, draw_shape):
    art = Image.new('RGBA', (width * S, height * S))
    draw_shape(ImageDraw.Draw(art), width * S, height * S)
    alpha = art.getchannel('A')
    border = alpha.filter(ImageFilter.GaussianBlur(7 * S))
    border = border.point(lambda a: 255 if a > 8 else 0)
    shadow = ImageChops.offset(border, 0, 2 * S).filter(ImageFilter.GaussianBlur(3 * S))
    out = Image.new('RGBA', art.size)
    out.paste((0, 0, 0, 255), mask=shadow.point(lambda a: a // 4))
    out.paste(WHITE + (255,), mask=border)
    out.alpha_composite(art)
    out.resize((width, height), Image.LANCZOS).save(f'{OUT}/{name}.png', optimize=True)


def text(draw, xy, value, size, fill=WHITE):
    draw.text(xy, value, font=ImageFont.truetype(FONT, size * S), fill=fill, anchor='mm')


def circle(draw, cx, cy, r, fill):
    draw.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=fill)


def line(draw, points, width, fill):
    scaled = [(x * S, y * S) for x, y in points]
    draw.line(scaled, fill=fill, width=width * S, joint='curve')
    for x, y in (points[0], points[-1]):
        circle(draw, x, y, width / 2, fill)


def poly(draw, points, fill):
    draw.polygon([(x * S, y * S) for x, y in points], fill=fill)


def star(d, w, h):
    points = []
    for i in range(10):
        r = 82 if i % 2 == 0 else 37
        a = -math.pi / 2 + i * math.pi / 5
        points.append((100 + r * math.cos(a), 105 + r * math.sin(a)))
    poly(d, points, YELLOW)


def check(d, w, h):
    circle(d, 100, 100, 80, GREEN)
    line(d, [(62, 103), (90, 131), (140, 74)], 20, WHITE)


def cross(d, w, h):
    circle(d, 100, 100, 80, RED)
    line(d, [(70, 70), (130, 130)], 20, WHITE)
    line(d, [(130, 70), (70, 130)], 20, WHITE)


def exclamation(d, w, h):
    circle(d, 100, 100, 80, RED)
    line(d, [(100, 56), (100, 112)], 24, WHITE)
    circle(d, 100, 145, 13, WHITE)


def question(d, w, h):
    circle(d, 100, 100, 80, BLUE)
    text(d, (100 * S, 103 * S), '?', 110)


def bulb(d, w, h):
    circle(d, 100, 96, 52, YELLOW)
    poly(d, [(68, 128), (132, 128), (122, 154), (78, 154)], YELLOW)
    for y in (164, 178):
        line(d, [(82, y), (118, y)], 9, DARK)
    for a in (-90, -38, 14, 166, 218):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        line(d, [(100 + 68 * c, 96 + 68 * s), (100 + 82 * c, 96 + 82 * s)], 9, ORANGE)


def pin(d, w, h):
    line(d, [(96, 120), (62, 172)], 11, DARK)
    poly(d, [(90, 62), (142, 114), (128, 128), (108, 122), (82, 96), (76, 76)], RED)
    line(d, [(98, 46), (158, 106)], 24, RED)
    line(d, [(70, 80), (124, 134)], 22, RED)


def warning(d, w, h):
    poly(d, [(100, 24), (182, 168), (18, 168)], ORANGE)
    line(d, [(100, 76), (100, 118)], 18, WHITE)
    circle(d, 100, 145, 11, WHITE)


def heart(d, w, h):
    circle(d, 68, 76, 42, RED)
    circle(d, 132, 76, 42, RED)
    poly(d, [(30, 94), (100, 174), (170, 94), (132, 62), (100, 88), (68, 62)], RED)


def arrow(d, w, h):
    line(d, [(32, 100), (132, 100)], 30, BLUE)
    poly(d, [(110, 46), (180, 100), (110, 154)], BLUE)


def flag(d, w, h):
    line(d, [(52, 30), (52, 174)], 13, DARK)
    poly(d, [(58, 34), (172, 34), (144, 68), (172, 104), (58, 104)], PURPLE)


def label(value, color):
    def draw_label(d, w, h):
        d.rounded_rectangle([14 * S, 18 * S, w - 14 * S, h - 18 * S], 22 * S, fill=color)
        text(d, (w / 2, h / 2), value, 40 if len(value) < 8 else 34)

    return draw_label


for name, shape in [
    ('estrella', star), ('hecho', check), ('mal', cross),
    ('importante', exclamation), ('duda', question), ('idea', bulb),
    ('chincheta', pin), ('aviso', warning), ('corazon', heart),
    ('flecha', arrow), ('bandera', flag),
]:
    sticker(name, 200, 200, shape)

for name, value, color in [
    ('etiqueta-importante', 'IMPORTANTE', RED),
    ('etiqueta-examen', 'EXAMEN', PURPLE),
    ('etiqueta-repasar', 'REPASAR', ORANGE),
    ('etiqueta-ojo', '¡OJO!', BLUE),
    ('etiqueta-hecho', 'HECHO', GREEN),
]:
    sticker(name, 300, 110, label(value, color))
