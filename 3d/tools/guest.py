"""빚쟁이 도트 그림: 32x44 칸 10장을 art/guest.png 로 찍는다. 실행: python3 tools/guest.py  (Pillow 필요)

굵은 칸, 적은 색, 외곽선 없는 큼직한 색 덩어리. 낮고 넓은 갓을 눌러써서 얼굴은 그늘뿐이고,
목까지 여민 망토가 몸을 통째로 덮는다. 가슴의 옥색 고름과 엽전만 색이 있다.
차례: 기다림 2, 두드림 2(들기, 치기), 투덜 2(돌아섬), 화남 2(망토를 펼침), 기쁨 2(엽전 꾸러미)
"""
import os
from PIL import Image

W, H = 32, 44
rgb = lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
K = "#08080c"  # 얼굴 그늘
D, M, L, T = "#1d1e28", "#30323f", "#454856", "#5a5e6b"  # 망토: 어두운 쪽부터 밝은 쪽
JADE, JADE2 = "#8fb09c", "#557566"  # 고름
SK, SK2 = "#75574c", "#4a3634"
G1, G2, G3 = "#f2cf6a", "#b98530", "#6d4a1e"
RED, RED2 = "#6e2024", "#421519"


class Pic:
    def __init__(s):
        s.im = Image.new("RGBA", (W, H))
        s.px = s.im.load()

    def dot(s, x, y, c):
        if 0 <= x < W and 0 <= y < H:
            s.px[x, y] = rgb(c)

    def row(s, y, *spans):
        """한 줄: (왼쪽, 오른쪽, 색)을 차례로 칠한다"""
        for a, b, c in spans:
            for x in range(a, b + 1):
                s.dot(x, y, c)

    def art(s, x, y, rows, key):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in key:
                    s.dot(x + i, y + j, key[ch])


def hat(s, y=0, x=0, back=False, dip=0, face=True):
    """갓: 낮은 모자집과 아주 넓은 챙. 왼쪽 챙은 들리고 오른쪽 챙은 처진다"""
    R = lambda j, *sp: s.row(y + j, *[(a + x, b + x, c) for a, b, c in sp])
    # 챙 아래 어둠. 얼굴은 여기서 끝난다
    for j in range(10, 16 if face else 0):
        R(j, (10, 22, K)) if not back else R(j, (10, 22, D), (12, 16, M))
    if face and not back:
        for j in range(10, 16):
            R(j, (8, 10, L), (8, 8, T), (20, 23, M), (22, 23, D))  # 얼굴 양옆을 감싼 두건
        R(12, (11, 11, L), (19, 19, M))
        R(13, (11, 12, L), (13, 17, "#2b1f20"), (18, 19, M))  # 턱 끝만 아주 희미하게
    R(1, (14, 17, L), (17, 18, M))
    R(2, (12, 17, L), (13, 14, T), (18, 20, M))
    R(3, (11, 17, L), (12, 14, T), (17, 21, M))
    R(4, (11, 16, L), (11, 13, T), (17, 21, M), (20, 21, D))
    R(5, (10, 22, D), (10, 15, JADE2))
    R(6, (4, 15, T), (16, 25, L))
    R(7, (0, 11, T), (12, 21, L), (22, 29, M))
    R(8, (1, 7, L), (8, 20, M), (21, 31, D))
    R(9, (7, 26, D), (27, 31, D))
    R(10, (28, 31, D))
    for j in range(dip):
        R(10 + j, (8 + j, 25 - j, D))


def cloak(s, y=0, k=0):
    """목까지 여민 망토. 왼쪽 앞은 밝고 오른쪽 뒤는 어둡다"""
    y -= 2
    s.row(14 + y, (9, 13, T), (18, 23, D))  # 세운 깃
    s.row(15 + y, (8, 23, M), (8, 14, T))
    s.row(16 + y, (8, 23, M), (8, 15, L))
    s.row(17 + y, (8, 24, D), (9, 12, M))
    e = [(6, 25), (5, 26), (4, 27), (3, 28), (3, 28)]
    for i in range(18 + y, H):
        j = i - 18 - y
        a, b = e[j] if j < 5 else (2, 29 + (k if j > 13 else 0))
        s.row(i, (a, b, M), (a, 15 - j // 7, L), (b - 5 - j // 8, b, D))
        if j < 11:  # 어깨에 떨어진 빛: 비스듬한 덩어리
            s.row(i, (a, max(a, 11 - j), T))
        if j > 3:  # 여밈 선과 주름
            s.dot(16 - j // 7, i, D)
        if j > 8:
            s.dot(8 - j // 9, i, M)
            s.dot(20, i, D)
        if j > 12:
            s.dot(5, i, M)


def ribbon(s, y=0, k=0):
    y -= 1
    s.row(19 + y, (14, 18, JADE), (17, 18, JADE2))
    s.row(20 + y, (15, 17, JADE2))
    for j in range(6):
        s.dot(14 - (k if j > 2 else 0), 21 + y + j, JADE if j < 5 else JADE2)
        if j < 4:
            s.dot(17 + (k if j > 1 else 0), 21 + y + j, JADE2)


def arm(s, top, a=0, b=8):
    """망토를 젖히고 나온 소매"""
    for i in range(top, H):
        j = i - top
        r = min(b + 1, b - 2 + j // 2)
        s.row(i, (a, r, D), (a, r - 3, M), (a, a + 1, L))
        s.dot(r + 1, i, K)


FIST = ["shshs.", "sssss,", "s,,ss,", "ssss,,", ".s,,, "]
BIG = [" shs hs ", "sshsshs,", "sshsshs,", "sssssss,", "s,,,,ss,", "ssssss,,", " ssss,, "]
SKEY = {"s": SK, "h": SK2, ",": SK2, ".": SK2}


def wait(k):
    s = Pic()
    hat(s, k)
    cloak(s, k)
    ribbon(s, k, k)
    return s


def knock(k):
    s = Pic()
    hat(s, k, k + 1)
    cloak(s, k)
    ribbon(s, k, k)
    if k == 0:
        arm(s, 20, 1, 7)
        s.art(1, 15, FIST, SKEY)
    else:
        arm(s, 20, 0, 9)
        s.art(1, 13, BIG, SKEY)
        for x, y in [(0, 11), (3, 11), (4, 10), (8, 11), (9, 10), (0, 12)]:
            s.dot(x, y, "#ddd8bd")
    return s


def grumpy(k):
    """등을 돌리고 갓만 기울인다"""
    s = Pic()
    hat(s, 1, -1 - k, True)
    s.row(16, (8, 22, M), (8, 12, L))
    s.row(17, (7, 23, D), (8, 11, M))
    for i in range(18, H):
        j = i - 18
        a, b = max(2, 6 - j), min(29, 25 + j)
        s.row(i, (a, b, M), (a, 9 - j // 5, L), (18 + j // 6, b, D))
        if j < 8:
            s.row(i, (a, max(a, 9 - j), T))
        s.dot(14, i, D)
        if j > 4:
            s.dot(11 - j // 8, i, D)
            s.dot(22 + j // 7, i, M)
    # 뒤로 늘어진 갓끈
    for j in range(8):
        s.dot(19 + (k if j > 3 else 0), 11 + j, JADE if j % 2 else JADE2)
    return s


def angry(k):
    """망토를 활짝 펼치고 몸을 숙여 덮쳐 온다"""
    s = Pic()
    for i in range(12 - k, H):
        j = i - 12 + k
        a, b = max(0, 5 - j * 2), min(31, 26 + j * 2)
        s.row(i, (a, b, M), (a, a + 4, L), (b - 4, b, D))
        if j > 4:  # 붉은 안감
            s.row(i, (5, 26, RED2), (7, 11, RED), (12, 21, D), (15, 18, K))
        if j < 3:
            s.row(i, (a, a + 2, T))
    hat(s, 4 + k, 0, dip=1)
    for i, (a, b) in enumerate([(8, 23), (7, 24), (8, 24), (11, 21)]):
        s.row(18 + k + i, (a, b, M), (a, a + 6, T if i < 1 else L), (b - 5, b, D))
    # 유리를 내리친 손
    palm = ["s s s   ", "s s s s ", "s,s,s,s ", "ssssssss", "ssssss,s", "sssss,, ", " sss,,  "]
    for i in range(27 - k, H):
        s.row(i, (0, 8, D), (0, 5, M), (0, 2, L))
    s.art(1, 20 - k, palm, SKEY)
    return s


def happy(k):
    """갓이 얼굴을 다 덮도록 숙여 인사하고 엽전 꾸러미를 받아 든다"""
    s = Pic()
    cloak(s, 1)
    ribbon(s, 2, 0)
    hat(s, 3 + k, 0, dip=2, face=False)
    arm(s, 23, 1, 7)
    s.art(2, 18, FIST, SKEY)
    for i in range(5):
        x, y = 3 + (k if i > 2 else 0), 23 + i * 3
        s.row(y, (x, x + 3, G1), (x + 3, x + 3, G2))
        s.row(y + 1, (x, x + 3, G2), (x + 1, x + 1, K))
        s.row(y + 2, (x, x + 3, G3))
    if k:
        for x, y in [(8, 24), (7, 25), (8, 25), (9, 25), (8, 26)]:
            s.dot(x, y, "#fff3c4")
    return s


def backlight():
    """빚쟁이가 왔을 때 뒷문 발 너머에서 비치는 불빛. 검은 모습이 이 빛 앞에 또렷이 선다"""
    im = Image.new("RGBA", (36, 44))
    tone = ["#1b1a16", "#33291b", "#544024", "#7a5a2f", "#a37a40", "#c79a58"]
    bay = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    for y in range(44):
        for x in range(36):
            d = (((x - 17.5) / 23.0) ** 2 + ((y - 15) / 32.0) ** 2) ** 0.5
            v = 5.2 * max(0.0, 1.0 - d) + (bay[(y % 4) * 4 + x % 4] / 16.0 - 0.5) * 0.7
            if x % 6 == 5:  # 비닐 발의 이음매
                v -= 1.0
            im.putpixel((x, y), rgb(tone[max(0, min(5, round(v)))]))
    return im


if __name__ == "__main__":
    fr = [f(k) for f in (wait, knock, grumpy, angry, happy) for k in (0, 1)]
    sheet = Image.new("RGBA", (W * len(fr), H))
    for i, f in enumerate(fr):
        sheet.paste(f.im, (i * W, 0))
    sheet.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/guest.png"))
    backlight().save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/guest_light.png"))
