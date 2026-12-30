"""빚쟁이 도트 그림: 32x44 칸 10장을 art/guest.png 로 찍는다. 실행: python3 tools/guest.py  (Pillow 필요)

굵은 칸, 적은 색, 외곽선 없는 큼직한 색 덩어리. 낮고 넓은 갓을 눌러써서 얼굴은 그늘뿐이고,
어깨가 각진 어두운 양복에 검은 넥타이를 맸다. 셔츠, 갓의 띠, 엽전만 눈에 띈다.
차례: 기다림 2, 두드림 2(들기, 치기), 투덜 2(돌아섬), 화남 2(덮쳐 옴), 기쁨 2(엽전 꾸러미)
"""
import os
from PIL import Image

W, H = 32, 44
rgb = lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
K = "#08080c"  # 얼굴 그늘
D, M, L, T = "#1d1e28", "#30323f", "#454856", "#5a5e6b"  # 양복: 어두운 쪽부터 밝은 쪽
JADE, JADE2 = "#8fb09c", "#557566"  # 갓의 띠와 끈
W1, W2 = "#a9a89c", "#6f706c"  # 셔츠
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
    for j in range(10, 17 if face else 0):
        if back:
            R(j, (11, 21, D), (12, 15, M))
        else:
            e = max(0, j - 13)
            R(j, (10 + e, 21 - e, K), (10 + e, 10 + e, L), (20 - e, 21 - e, D))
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


def suit(s, y=0, x=0, lean=0):
    """어깨가 각진 양복 윗옷. 왼쪽 앞은 밝고 오른쪽은 어둡다"""
    e = [(9, 22), (6, 25), (4, 27), (3, 28)]
    for i in range(17 + y, H):
        j = i - 17 - y
        a, b = e[j] if j < 4 else (2, 29)
        a, b = max(0, a - lean), min(W - 1, b + lean)
        s.row(i, (a, b, M), (a, 11, L), (21, b, D))
        if j < 5:  # 어깨에 떨어진 빛
            s.row(i, (a, 11 - j, T))
        elif j < 12:
            s.dot(a, i, T)
        if j > 6:  # 몸통과 팔 사이
            q = 1 if j > 13 else 0
            s.row(i, (7 + q, 7 + q, K), (24 - q, 24 - q, K), (8 + q, 11, M))
            s.row(i, (5, 6 + q, M))
    chest(s, y, x)


def chest(s, y=0, x=0, n=12):
    """셔츠, 검은 넥타이, 깃"""
    for j in range(n):
        i = 16 + y + j
        w = 4 - j * 4 // n  # 셔츠가 보이는 반폭
        a, b = 15 - w + x, 16 + w + x
        s.row(i, (a - 3, a - 1, L if j % 11 else M), (b + 1, b + 3, M))
        s.row(i, (a, b, W1), (17 + x, b, W2))
        s.dot(a - 1, i, D)  # 깃과 셔츠 사이의 그늘
        s.dot(b + 1, i, D)
        if j == 5:  # 깃의 파임
            s.row(i, (a - 4, a - 2, D), (b + 2, b + 4, D))
        if j < 5:
            s.dot(a - 3, i, T)
    s.row(16 + y, (12 + x, 19 + x, K), (12 + x, 13 + x, W1), (18 + x, 19 + x, W2))
    s.row(17 + y, (14 + x, 17 + x, K), (14 + x, 14 + x, D))  # 넥타이 매듭
    for j in range(2, n + 1):
        s.row(16 + y + j, (15 + x, 16 + x, K), (15 + x, 15 + x, D))
    for i in range(17 + y + n, H):  # 여밈과 단추
        s.dot(16 + x, i, D)
    s.dot(17 + x, 20 + y + n, T)
    s.dot(17 + x, 26 + y + n, T)


def arm(s, top, a=0, b=7):
    """들어 올린 팔: 셔츠 소맷부리와 양복 소매"""
    s.row(top, (a + 1, b - 1, W1), (b - 2, b - 1, W2))
    for i in range(top + 1, H):
        s.row(i, (a, b, D), (a, b - 2, M), (a, a + 2, L))
        s.dot(b + 1, i, K)


FIST = ["shshs.", "sssss,", "s,,ss,", "ssss,,", ".s,,, "]
BIG = [" shs hs ", "sshsshs,", "sshsshs,", "sssssss,", "s,,,,ss,", "ssssss,,", " ssss,, "]
SKEY = {"s": SK, "h": SK2, ",": SK2, ".": SK2}


def wait(k):
    s = Pic()
    suit(s, k)
    hat(s, k)
    return s


def knock(k):
    s = Pic()
    suit(s, k, 0)
    hat(s, k, k + 1)
    if k == 0:
        arm(s, 21, 1, 7)
        s.art(1, 16, FIST, SKEY)
    else:
        arm(s, 20, 0, 8)
        s.art(1, 13, BIG, SKEY)
        for x, y in [(0, 11), (3, 11), (4, 10), (8, 11), (9, 10), (0, 12)]:
            s.dot(x, y, "#ddd8bd")
    return s


def grumpy(k):
    """등을 돌리고 갓만 기울인다"""
    s = Pic()
    e = [(9, 22), (6, 25), (4, 27), (3, 28)]
    for i in range(17, H):
        j = i - 17
        a, b = e[j] if j < 4 else (2, 29)
        s.row(i, (a, b, M), (a, 10, L), (20, b, D))
        if j < 5:
            s.row(i, (a, 10 - j, T))
        if j > 6:
            s.dot(7, i, K)
            s.dot(24, i, K)
        if j > 1:  # 등솔기
            s.dot(15, i, D)
        if j > 20:
            s.dot(16, i, K)
    hat(s, 1, -1 - k, True)
    s.row(17, (10, 20, W2), (10, 14, W1))  # 뒤로 보이는 셔츠 깃
    s.row(18, (9, 21, D), (9, 13, L))
    for j in range(8):  # 뒤로 늘어진 갓끈
        s.dot(19 + (k if j > 3 else 0), 11 + j, JADE if j % 2 else JADE2)
    return s


def angry(k):
    """윗옷 자락을 벌리고 두 팔로 유리를 짚으며 덮쳐 온다"""
    s = Pic()
    for i in range(16 + k, H):
        j = i - 16 - k
        a, b = max(0, 6 - j * 2), min(31, 25 + j * 2)
        s.row(i, (a, b, M), (a, 8, L), (23, b, D))
        if j < 4:
            s.row(i, (a, 8 - j, T))
        if j > 6:  # 벌어진 자락 안쪽의 붉은 안감과 셔츠
            w = min(3, (j - 6) // 3)
            s.row(i, (11 - w, 20 + w, RED2), (11 - w, 12, RED), (13, 18, W2), (13, 14, W1))
            s.dot(10 - w, i, K)
            s.dot(21 + w, i, K)
    chest(s, 4 + k, 0, 7)
    for i in range(28 + k, H):  # 앞으로 흔들리는 넥타이
        q = (i - 28) // 5 * (1 if k else -1)
        s.row(i, (13, 18, W2), (13, 14, W1))
        if i < 40:
            s.row(i, (15 + q, 16 + q, K))
    hat(s, 4 + k, 0, dip=1)
    palm = ["s s s  ", "s s s s", "s,s,s,s", "sssssss", "sssss,s", "ssss,, ", " ss,,  "]
    for x, m in ((0, 1), (24, -1)):
        s.row(27 - k, (x + 1, x + 6, W1 if m > 0 else W2))
        for i in range(28 - k, H):
            s.row(i, (x, x + 7, M if m > 0 else D), (x, x + 2, L if m > 0 else M))
        s.art(x + (0 if m > 0 else 1), 20 - k, [q[::m] for q in palm], SKEY)
    return s


def happy(k):
    """갓이 얼굴을 다 덮도록 숙여 인사하고 엽전 꾸러미를 받아 든다"""
    s = Pic()
    suit(s, 1)
    s.row(15, (12, 20, D))
    s.row(16, (12, 19, K))
    hat(s, 4 + k, 0, dip=2, face=False)
    arm(s, 24, 1, 7)
    s.art(2, 19, FIST, SKEY)
    for i in range(5):
        x, y = 3 + (k if i > 2 else 0), 25 + i * 3
        s.row(y, (x, x + 3, G1), (x + 3, x + 3, G2))
        s.row(y + 1, (x, x + 3, G2), (x + 1, x + 1, K))
        s.row(y + 2, (x, x + 3, G3))
    if k:
        for x, y in [(8, 26), (7, 27), (8, 27), (9, 27), (8, 28)]:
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
