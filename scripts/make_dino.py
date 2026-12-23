#!/usr/bin/env python3
"""공룡 시트를 코드로 그린다. 원본 그림 없이 새로 그렸다.

부품을 글자 지도(앞 숫자는 줄, 글자는 색, 좌표는 대기 1장 기준)로 적고 장마다 위치를 옮겨 겹친 뒤 테두리를 그린다.
프리셋은 색만 다르다. 수정하면 이 스크립트를 실행한 뒤 make_characters.py 로 지도를 다시 만든다.
"""
import json
import pathlib
from PIL import Image

DIR = "offiky/Assets.xcassets/characters/dino_%s.imageset"
CELL = 24
# 테두리 O, 등 S, 앞 B, 먼 쪽 다리 F, 배 C, 골판 A, 혀 R, 흰자·이빨 W
PRESETS = {
    "green": "17381f 3a8f36 6cc644 2f7630 fff0c4 ff8b38 ff8fa0 ffffff",
    "mint": "123c42 23998a 4bd3b0 1e8174 fff0c4 ff8b38 ff8fa0 ffffff",
}

PARTS = """
skull
02 .........SSB
03 ........SSSBB
04 ........SSSBBBBBB
05 ........SSSBBBBBFB
06 ........SSSBBBBBBB
07 ........SSSBBBBBBB
08 ........SSSBBBBBBB

eye
05 .........WOW
06 .........WOW
07 .........WWW

shock
04 .........WWW
05 .........WOW
06 .........WWW

pain
04 ..........OO
05 ...........OO
06 ............OO
07 ...........OO
08 ..........OO

grin
09 ........SSSBOWOOW
10 ........SSSBBBBB
11 ........SSSBBBB
12 ............OOO

yell
09 ........SSSBOWOOW
10 ........SSSBOOOOO
11 ........SSSBORRR
12 ........SSSBBBBBB
13 .........SSBBBBB
14 ............OOO

crest
03 .......A
04 .....AAA
05 ......AA
07 ......AA
08 .....AAA
09 ......AA
11 ......AA
12 ......AA
13 .......A

crestlow
03 .......A
04 .....AAA
05 ......AA

spine
08 ........A
09 ......AAA
10 .......AA
10 ....A
11 ...AAA

trunk
11 ........SSSC
12 ........SSCCC
13 ........SSCCCC
14 ......SSSBCCCC
15 .....SSBBBCCCC
16 ......BBBBBB

lean
10 .......SSSCC
11 .......SSSCC
12 .......SSSCCC
13 .......SSBCCCC
14 ......SSBBCCCC
15 .....SSBBBCCCC
16 ......BBBBBB

low
10 .........SSSS
11 .......SSSSSSSS
12 .......SSSSBBBB
13 ......SSSBBBBBB
14 .....SSSBBCCCC
15 .....SSBBBCCCCC

tail
12 ...S
13 ...SS
14 ...SSSSSS
15 ....SSSSS

tailup
11 ...S
12 ...SS
13 ...SSS
14 ....SSSSS
15 ....SSSSS

tailhigh
08 .S
09 .SS
10 .SS
11 .SSS
12 ..SSS
13 ..SSSSS
14 ...SSSSS
15 .....SSS

taildown
13 ..SS
14 ..SSSSSSS
15 ....SSSSS

back
10 .S
11 .SSS
12 ..SSSSSS
13 ....SSSSS

backup
09 .S
10 .SS
11 ..SSSS
12 ...SSSSSS
13 .....SSSS

backdown
11 .SS
12 .SSSSSSS
13 ...SSSSSS

arm
14 .............BBB
15 ...............B

armup
13 ................B
14 .............BBB

near
16 ......BBBBBB
17 ......BBBB
18 .......BB
19 .......BBB

far
16 ............FFF
17 ............FFF
18 .............FF
19 .............FFF

contact
16 ........BBBBB
17 ..........BBB
18 ............BB
19 ............BBB

mid
16 ........BBBB
17 .........BBB
18 ..........BB
19 ..........BBB

push
16 ......BBBBB
17 .......BBB
18 .......BB
19 .......BBB

toe
16 ......BBBB
17 .....BBB
18 .....BB
19 .....BB

pass
16 .....BBBB
17 ....BBB
18 ....BB

reach
16 .........BBBB
17 ............BB
18 .............BBB

rcontact
15 ........BBB
16 .........BBBB
17 ...........BBB
18 ............BB
19 ............BBB

rmid
15 .......BBBB
16 .......BBBB
17 .......BBB
18 .......BB
19 .......BBB

rpush
15 .....BBBBB
16 .....BBBB
17 ....BBB
18 ...BB

rtrail
15 .....BBBB
16 ....BBB
17 ...BBB

rtuck
15 .........BB
16 .........BBBBB
17 ............BB

rreach
15 .........BB
16 ..........BBB
17 ............BB
18 ............BBB

jnear
16 .....BBBBB
17 .....BBB
18 ....BB
19 ....BB

jfar
16 .........FFFF
17 ..........FFF
18 ..........FF

kick
16 ...........FFFF
17 .............FFF
18 ..............FF

skid
16 ...........FFFF
17 .............FF
18 .............FFF
19 .............FF
"""


def parse(text):
    """이름 → [(x, y, 색)]"""
    parts, name = {}, None
    for line in text.split("\n"):
        if line[:2].isdigit():
            parts[name] += [(x, int(line[:2]), c) for x, c in enumerate(line[3:]) if c != "."]
        elif line.strip():
            name = line.strip()
            parts[name] = []
    return parts


PARTS = parse(PARTS)
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))


def frame(*layers, flash=False):
    """layers 는 뒤에서 앞 순서의 (부품, dx, dy). 이름이 - 로 시작하면 먼 쪽 다리 색으로 칠한다"""
    grid = {}
    for name, dx, dy in layers:
        cells = {(x + dx, y + dy): "F" if name[0] == "-" else c for x, y, c in PARTS[name.lstrip("-")]}
        # 한 색으로 된 부품(꼬리·가까운 다리·팔)은 먼 쪽 다리와 맞닿는 곳에 테두리를 그려 구분한다
        if set(cells.values()) in ({"B"}, {"S"}):
            for x, y in cells:
                for a, b in N4:
                    if grid.get((x + a, y + b)) == "F":
                        grid[x + a, y + b] = "O"
        grid.update(cells)
    for x, y in [p for p, c in grid.items() if c != "O"]:
        for a, b in N4:
            grid.setdefault((x + a, y + b), "O")
    # 사방이 막힌 빈칸 하나는 구멍이 뚫린 것처럼 보이므로 테두리 색으로 칠한다
    grid |= {(x, y): "O" for x in range(CELL) for y in range(CELL)
             if (x, y) not in grid and all((x + a, y + b) in grid for a, b in N4)}
    return dict.fromkeys(grid, "W") if flash else grid


def stand(h=(0, 0), eye="eye", mouth="grin", trunk="trunk", body=(0, 0), tail="tail", near="near", far="far",
          arm="arm", a=(0, 0), foot=0, **kw):
    """선 자세. 머리·팔·꼬리는 몸통과 함께 움직이고 발은 바닥에 고정한다"""
    x, y = body
    head = x + h[0], y + h[1]
    return frame((far, foot, 0), (tail, x, y), (trunk, x, y), (near, foot, 0), ("crest", *head), ("skull", *head),
                 (mouth, *head), (eye, *head), (arm, x + a[0], y + a[1]), **kw)


def run(near, far, tail="back", dy=0):
    """몸을 눕힌 자세. 숙이기와 달리기가 머리·몸통 위치를 공유한다"""
    head = 4, dy + 3
    return frame((far, 0, 0), (tail, 0, dy), ("low", 0, dy), (near, 0, 0), ("spine", 0, dy),
                 ("crestlow", *head), ("skull", *head), ("grin", *head), ("eye", *head))


HURT = dict(eye="pain", mouth="yell", h=(-1, -1), trunk="lean", body=(-2, 0), tail="tailup", far="skid", a=(1, 0), foot=-1)

ROWS = [
    # 대기: 숨 쉴 때 머리가 한 칸 내려가고 꼬리 끝이 흔들린다
    [stand(tail="tailup"), stand(h=(0, 1), a=(0, 1)), stand(h=(0, 1), a=(0, 1), tail="taildown"), stand()],
    # 걷기: 발을 딛는 2·5장에서 머리가 한 칸 내려간다
    [stand(near="reach", far="-push", tail="tailup", a=(-1, 0)),
     stand(near="contact", far="-toe", h=(0, 1)),
     stand(near="mid", far="-pass", tail="taildown"),
     stand(near="push", far="-reach", tail="taildown", a=(-1, 0)),
     stand(near="toe", far="-contact", h=(0, 1)),
     stand(near="pass", far="-mid", tail="tailup")],
    # 피격
    [stand(eye="shock", h=(-1, 0), trunk="lean"),
     stand(eye="pain", mouth="yell", h=(-1, -1), trunk="lean", body=(-1, 0), tail="taildown", far="kick", a=(1, 0)),
     stand(**HURT, flash=True), stand(**HURT)],
    # 점프
    [stand(body=(0, 1), h=(1, 0), tail="tailup"),
     stand(mouth="yell", h=(0, -1), arm="armup", tail="taildown", near="jnear", far="jfar"),
     stand(tail="tailhigh", near="push", far="-reach", arm="armup", a=(-1, 0))],
    # 숙이기
    [run("near", "far")],
    # 달리기: 발을 딛는 2·5장에서 머리가 한 칸 내려간다
    [run("rreach", "-rpush", "back", -1), run("rcontact", "-rtrail", "backup"), run("rmid", "-rtuck", "backup"),
     run("rpush", "-rreach", "back", -1), run("rtrail", "-rcontact", "backdown"), run("rtuck", "-rmid", "backdown")],
]


def paint(codes):
    color = {k: tuple(bytes.fromhex(v)) + (255,) for k, v in zip("OSBFCARW", codes.split())}
    sheet = Image.new("RGBA", (CELL * 6, CELL * 6))
    for r, row in enumerate(ROWS):
        for c, grid in enumerate(row):
            for (x, y), k in grid.items():
                assert 0 <= x < CELL and 0 <= y < CELL, f"{r + 1}행 {c + 1}장: ({x}, {y}) 가 칸 밖이다"
                sheet.putpixel((c * CELL + x, r * CELL + y), color[k])
    return sheet


if __name__ == "__main__":
    for name, codes in PRESETS.items():
        folder = pathlib.Path(DIR % name)
        folder.mkdir(exist_ok=True)
        (folder / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"dino_{name}.png", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"template-rendering-intent": "original", "preserves-vector-representation": False},
        }, indent=2))
        paint(codes).save(folder / f"dino_{name}.png")
        print(folder)
