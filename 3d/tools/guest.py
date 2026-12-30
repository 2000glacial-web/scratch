"""빚쟁이 도트 그림: 64x80 칸 10장을 art/guest.png 로 찍는다. 실행: python3 tools/guest.py  (Pillow 필요)

부드럽게 줄인 그림이 아니라 칸 하나하나를 정해진 색으로만 칠한다.
빛은 왼쪽 위에서 온다. 얼굴은 모자 그늘이라 담뱃불만 보인다.
차례: 기다림 2, 두드림 2(들기, 치기), 투덜 2, 화남 2, 기쁨 2
"""
import os
from PIL import Image, ImageDraw

W, H = 64, 80
VOID, INK, D1, D2, D3, D4 = "#07070c", "#0d0e16", "#151926", "#202739", "#2e3a50", "#44566a"
RIM, RIM2 = "#7fb0a8", "#4f7476"
R1, R2, R3 = "#360d16", "#5c1620", "#8c2529"
S1, S2, S3 = "#3f2829", "#6c4840", "#9d7260"
G1, G2, G3 = "#7d5718", "#d9a02c", "#ffe07a"
E1, E2, E3 = "#8e2412", "#f0641e", "#ffc65a"
M1, M2, M3 = "#1c4530", "#3c7a50", "#84b880"
SM, SM2, PALE = "#66807e", "#3c4f50", "#cfc8ac"
rgb = lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


class Sprite:
    def __init__(s):
        s.im = Image.new("RGBA", (W, H))
        s.px = s.im.load()

    def dot(s, x, y, c):
        if 0 <= x < W and 0 <= y < H:
            s.px[x, y] = rgb(c)

    def dots(s, rows, x, y, key):
        """글자 그림을 그대로 찍는다. 빈칸은 비워 둔다"""
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in key:
                    s.dot(x + i, y + j, key[ch])

    def form(s, mask, base, light, dark, band=3, seam=INK):
        """덩어리 하나: 왼쪽 위 가장자리는 밝게, 오른쪽 아래는 바둑판 점을 거쳐 어둡게. 뒤 그림과는 어두운 한 칸으로 나눈다"""
        m = mask.load()
        on = lambda x, y: 0 <= x < W and 0 <= y < H and m[x, y]
        cells = [(x, y) for y in range(H) for x in range(W) if m[x, y]]
        if seam:
            for x, y in cells:
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= q[0] < W and 0 <= q[1] < H and not on(*q) and s.px[q][3]:
                        s.dot(*q, seam)
        for x, y in cells:
            r = next((k for k in range(1, band + 3) if not on(x + k, y) and x + k < W), 99)
            c = base
            if r <= band or (r <= band + 2 and (x + y) % 2):
                c = dark
            if light and (not on(x - 1, y) or not on(x, y - 1)) and r > 2 and x > 0:
                c = light
            s.dot(x, y, c)

    def poly(s, pts, *a, **k):
        m = Image.new("1", (W, H))
        ImageDraw.Draw(m).polygon([(round(x), round(y)) for x, y in pts], fill=1, outline=1)
        s.form(m, *a, **k)

    def limb(s, pts, w=10, c=(D2, D4, D1)):
        m = Image.new("1", (W, H))
        d = ImageDraw.Draw(m)
        for a, b in zip(pts, pts[1:]):
            d.line([a, b], fill=1, width=w)
        for x, y in pts:
            d.ellipse([x - w // 2, y - w // 2, x + w // 2 - 1, y + w // 2 - 1], fill=1)
        s.form(m, *c, band=2)


FIST = [" .33.33. ", "33233232.", "322322321", "322g22221", "3222GG221", "322222211", ".2222211.", " .11111. "]
BIG = ["  .33.333.33. ", " .332332332332.", "33223322332232.", "322232223222321", "322232223222321", "322222222222321", "32222GGG2222221", "3222GgGG2222211", "332222222222211", ".32222222222211", " .222222222211.", "  .1111111111. "]
KEY = {"3": S3, "2": S2, "1": S1, ".": INK, "g": G3, "G": G2}


def body(s, dy=0, hot=False):
    v = lambda p: [(x, y + dy) for x, y in p]
    m = lambda p: [(63 - x, y) for x, y in p]
    s.poly(v([(3, 84), (4, 54), (7, 47), (13, 43), (22, 40), (41, 40), (50, 43), (56, 47), (59, 54), (60, 84)]), D2, RIM2, D1, band=7)
    s.poly(v([(25, 41), (38, 41), (34, 72), (30, 72)]), R1, None, INK, band=3)
    for y in range(47, 66):  # 셔츠 주름
        if y % 5 != 1:
            s.dot(29 + (y - 47) // 9, y + dy, R2)
    for x, y in [(26, 45), (27, 47), (28, 48), (30, 49), (31, 49), (33, 49), (34, 48), (36, 47), (37, 45)]:  # 금목걸이
        s.dot(x, y + dy, G2)
        s.dot(x, y + dy + 1, G1)
    s.dot(30, 49 + dy, G3)
    lap = [(22, 40), (15, 50), (20, 52), (17, 55), (30, 79), (29, 60)]
    s.poly(v(lap), D3, D4, D2, band=1)
    s.poly(v(m(lap)), D2, D3, D1, band=2)
    col = [(20, 30), (15, 42), (27, 49), (24, 36)]
    s.poly(v(col), D3, E2 if hot else RIM, D2, band=2)
    s.poly(v(m(col)), D2, D3, D1, band=3)
    if hot:
        for x, y in [(4, 55), (4, 53), (5, 51), (6, 49), (7, 48), (9, 46), (11, 45), (13, 44)]:
            s.dot(x, y + dy, E2)
            s.dot(x + 1, y + dy, E1)


def hat(s, T, lift=0):
    U = lambda p: T([(x, y - lift) for x, y in p])
    s.poly(U([(19, 20), (19, 11), (21, 6), (25, 3), (29, 3), (32, 5), (35, 3), (39, 3), (42, 6), (44, 11), (44, 20)]), D2, RIM, D1, band=6)
    for p in [(32, 6), (32, 7), (31, 8), (31, 9), (32, 10), (32, 11)]:  # 정수리 골
        s.dot(*map(round, U([p])[0]), INK)
    s.poly(U([(19, 16), (32, 18), (44, 16), (44, 20), (19, 20)]), R2, R3, R1, band=5, seam=None)
    s.poly(U([(5, 23), (12, 20), (22, 19), (42, 19), (51, 20), (58, 23), (51, 26), (40, 28), (23, 28), (12, 26)]), D2, RIM, D1, band=9)
    for x in range(12, 50):  # 챙 아래 그늘
        p = U([(x, 27)])[0]
        s.dot(round(p[0]), round(p[1]), INK)


def head(s, dx=0, dy=0, tilt=0.0, ember=1, smile=False, lift=0):
    T = lambda p: [(x + dx + (24 - y) * tilt * 0.6, y + dy + (x - 32) * tilt) for x, y in p]
    P = lambda x, y: tuple(map(round, T([(x, y)])[0]))
    s.poly(T([(21, 20), (42, 20), (42, 33), (38, 39), (34, 42), (29, 42), (25, 39), (21, 33)]), VOID, None, VOID, seam=INK)
    for x, y in [(22, 33), (23, 35), (24, 37), (26, 39), (28, 40)]:  # 턱선만 희미하게
        s.dot(*P(x, y), S1)
    if smile:
        for x, y, c in [(27, 34, SM2), (28, 35, SM2), (29, 36, SM), (30, 36, SM), (31, 36, SM), (32, 36, SM), (33, 36, SM), (36, 34, SM2)]:
            s.dot(*P(x, y), c)
        a, b = P(34, 35)
        for i, j, c in [(0, 0, G3), (1, 0, G2), (0, 1, G2), (1, 1, G2)]:
            s.dot(a + i, b + j, c)
        if smile == 2:
            for k in (1, 2, 3):
                for i, j in ((k, 0), (-k, 0), (0, k), (0, -k)):
                    s.dot(a + i, b + j, "#fff6d0" if k < 3 else G2)
            s.dot(a, b, "#fff6d0")
    else:
        for x, c in [(35, SM), (36, PALE), (37, PALE), (38, PALE), (39, PALE)]:
            s.dot(*P(x, 36), c)
        a, b = P(40, 36)
        if ember == 1:
            s.dot(a, b, E2)
            s.dot(a + 1, b, E3)
        elif ember == 0:
            s.dot(a, b, E1)
            s.dot(a + 1, b, E2)
        else:  # 확 타오름: 얼굴 옆이 붉게 물든다
            for i in range(-3, 5):
                for j in range(-3, 4):
                    r = i * i + j * j
                    if r <= 2:
                        s.dot(a + i, b + j, E3)
                    elif r <= 5:
                        s.dot(a + i, b + j, E2)
                    elif r <= 10 and (i + j) % 2:
                        s.dot(a + i, b + j, E1)
            for x, y in [(33, 34), (34, 33), (34, 38), (35, 39), (32, 37)]:
                s.dot(*P(x, y), "#5a1810")
    hat(s, T, lift)


def smoke(s, k, dx=0, dy=0):
    a = [(43, 34), (43, 33), (44, 32), (44, 31), (45, 30), (44, 29), (47, 17), (48, 16), (48, 15), (47, 14), (47, 13), (48, 11), (49, 10), (48, 7)]
    b = [(43, 34), (44, 33), (44, 32), (43, 31), (44, 30), (45, 29), (48, 17), (47, 16), (47, 15), (48, 14), (49, 13), (49, 12), (47, 9), (48, 6)]
    for i, (x, y) in enumerate(a if k == 0 else b):
        s.dot(x + dx, y + dy, SM if i < 9 else SM2)


def idle(k):
    s = Sprite()
    s.limb([(9, 53), (7, 80)])
    body(s, k)
    s.limb([(54, 53 + k), (57, 80)])
    head(s, 0, k, ember=1 - k)
    smoke(s, k, 0, k)
    return s


def knock(k):
    s = Sprite()
    body(s)
    s.limb([(54, 53), (57, 80)])
    head(s, k, k, 0.04 * k)
    if k == 0:
        smoke(s, 0)
        s.limb([(10, 54), (6, 65), (9, 48)], 9)
        s.poly([(5, 43), (13, 43), (13, 46), (5, 46)], SM, PALE, SM2, band=2)
        s.dots(FIST, 5, 34, KEY)
    else:
        s.limb([(10, 54), (7, 66), (13, 51)], 10)
        s.poly([(7, 45), (18, 45), (18, 48), (7, 48)], SM, PALE, SM2, band=2)
        s.dots(BIG, 5, 33, KEY)
        for x, y in [(3, 30), (2, 29), (1, 28), (8, 29), (7, 28), (7, 27), (1, 35), (0, 35), (21, 31), (22, 30), (23, 29)]:
            s.dot(x, y, PALE)
    return s


def grumpy(k):
    s = Sprite()
    body(s)
    head(s, -2 - k, 2, -0.13, ember=k)
    s.limb([(9, 52), (8, 55), (36, 47)], 10)
    s.limb([(54, 52), (55, 54), (24, 51)], 10)
    s.poly([(20, 47), (23, 47), (23, 55), (20, 55)], SM, PALE, SM2, band=1)
    s.dots(FIST, 11, 47, KEY)
    for x, y in ([(51, 12), (52, 12), (53, 13), (53, 14), (54, 8), (55, 8), (56, 9), (57, 10), (57, 11)] if k else [(52, 13), (53, 13), (54, 14), (54, 15)]):
        s.dot(x, y, SM)
    return s


def angry(k):
    s = Sprite()
    s.limb([(9, 55), (7, 80)])
    body(s, 1, hot=True)
    head(s, 2, 4 + k, 0.09, ember=2 if k else 1)
    s.limb([(54, 54), (58, 62), (47, 51)], 11)
    s.poly([(41, 45), (44, 45), (44, 54), (41, 54)], SM, PALE, SM2, band=1)
    x0 = 18 - k * 2
    s.dots(["            .33333. ", " .333333333322222.", "32222222222222221.", ".1111111132222221.", "       .33222222211", "       32222G222211", "       .1122222221.", "        .3322222211", "        .112222211.", "          .11111.  "], x0 + 5, 44, KEY)
    for x, y in [(56, 14), (57, 13), (58, 12), (59, 11), (58, 18), (59, 18), (60, 17), (61, 17), (52, 9), (52, 8), (53, 7), (53, 6)]:
        s.dot(x + k, y - k, R3 if k else E1)
        s.dot(x + k, y - k + 1, E2 if k else R3)
    return s


def happy(k):
    s = Sprite()
    body(s)
    head(s, -1, k, -0.05, smile=1 + k, lift=2 * k)
    s.limb([(10, 54), (5, 70), (12, 65)], 10)
    for i, (x, y, sl) in enumerate([(1, 47, -.35), (6, 44, -.15), (12, 43, .06), (18, 45, .3)]):  # 부채처럼 편 돈
        s.poly([(x, y), (x + 8, y - 1 + (i > 1)), (x + 8 - sl * 16, y + 17), (x + 2 - sl * 16, y + 17)], M2, M3, M1, band=1)
        for a, b in [(3, 5), (4, 5), (3, 6), (4, 6), (3, 7), (4, 7)]:
            s.dot(x + a + (1 if sl < 0 else 0), y + b, M1)
    s.dots(FIST, 9, 58, KEY)
    s.limb([(54, 53), (61, 42), (57, 31)], 9)
    s.poly([(52, 27), (60, 27), (60, 29), (52, 29)], SM, PALE, SM2, band=2)
    s.dots(FIST, 51, 18 - 2 * k, KEY)
    return s


if __name__ == "__main__":
    fr = [f(k) for f in (idle, knock, grumpy, angry, happy) for k in (0, 1)]
    sheet = Image.new("RGBA", (W * len(fr), H))
    for i, f in enumerate(fr):
        sheet.paste(f.im, (i * W, 0))
    sheet.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/guest.png"))
