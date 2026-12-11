"""WORK 물건 대나무 숲. 어두운 뒤 줄 네 대 앞에 밝은 앞 줄 세 대가 서고, 줄기마다 끝이 뾰족한 잎이 붙는다"""
import math
from PIL import Image

OUT = "offiky/Assets.xcassets/bamboo.imageset/bamboo.png"
INK = (40, 40, 52, 255)
FRONT = dict(hi=(170, 220, 110, 255), lo=(92, 184, 104, 255), node=(47, 138, 79, 255),
             leaf=(116, 199, 106, 255), shade=(47, 138, 79, 255))
BACK = dict(hi=(92, 168, 96, 255), lo=(52, 120, 76, 255), node=(31, 95, 63, 255),
            leaf=(72, 150, 88, 255), shade=(31, 95, 63, 255))
N4 = [(1, 0), (-1, 0), (0, 1), (0, -1)]
SUB = [(i + .5) / 4 - .5 for i in range(4)]
# 왼쪽 x, 줄기 꼭대기, 색, 잎(각도, 붙는 높이, 방향), 잎 길이. 뒤 줄부터 그린다
PLANTS = [
    (3, 5, BACK, [(110, 6, -1)], 4),
    (19, 6, BACK, [(70, 7, 1)], 4),
    (8, 2, BACK, [(40, 3, 1)], 5),
    (14, 4, BACK, [(140, 5, -1)], 5),
    (5, 8, FRONT, [(200, 10, -1)], 5),
    (17, 11, FRONT, [(30, 12, 1)], 5),
    (11, 5, FRONT, [(40, 6, 1), (195, 11, -1)], 6),
]


def lance(x0, y0, deg, length, width=2.6):
    """deg 방향(0 오른쪽, 90 위)으로 뻗는 양끝이 뾰족한 잎. 픽셀을 절반 넘게 덮으면 칠하고, 값은 잎 가운데 선에서 아래로 떨어진 정도다"""
    ux, uy = math.cos(math.radians(deg)), -math.sin(math.radians(deg))
    out = {}
    for y in range(24):
        for x in range(24):
            hits, side = 0, 0
            for a in SUB:
                for b in SUB:
                    dx, dy = x + a - x0, y + b - y0
                    u, v = dx * ux + dy * uy, -dx * uy + dy * ux
                    if 0 <= u <= length and abs(v) <= width / 2 * math.sin(math.pi * u / length) ** .7:
                        hits += 1
                        side += v
            if hits >= 8: out[(x, y)] = side
    return out


def plant(px, x, top, pal, leaves, length, bottom=22):
    """줄기와 잎을 한 덩어리로 칠하고 바깥 둘레에만 테두리를 두른다. 마디는 5줄마다"""
    body = {}
    for deg, y, side in leaves:
        for p, s in lance(x + 1.5 if side > 0 else x + .5, y + .5, deg, length).items():
            body[p] = pal["shade"] if s > 0 else pal["leaf"]
    for y in range(top, bottom + 1):
        node = (bottom - y) % 5 == 4 and y > top + 1
        body[(x, y)] = pal["node"] if node else pal["hi"]
        body[(x + 1, y)] = pal["node"] if node else pal["lo"]
    ring = {(x + dx, y + dy) for (x, y) in body for dx, dy in N4} - body.keys()
    for p in ring: px[p] = INK
    px.update(body)


px = {}
for args in PLANTS: plant(px, *args)
im = Image.new("RGBA", (24, 24))
for p, c in px.items(): im.putpixel(p, c)
im.save(OUT)
