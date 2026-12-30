"""결말 그림 네 장(160x80 도트)을 art/end_*.png 로 찍는다. 실행: python3 tools/endings.py"""
import math, random
from PIL import Image, ImageDraw
W, H = 160, 80
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def pal(im, x, y, cols, v):
    """0~1의 밝기를 색 차례에서 점무늬로 고른다"""
    v = max(0, min(0.999, v)) * (len(cols) - 1)
    i = int(v)
    im.putpixel((x, y), hx(cols[min(len(cols) - 1, i + (1 if v - i > (BAYER[y % 4][x % 4] + 0.5) / 16 else 0))]))


def new():
    im = Image.new('RGB', (W, H))
    return im, ImageDraw.Draw(im)


def pay():
    im, d = new()
    # 어두운 방 안, 가운데로 열린 문
    for y in range(H):
        for x in range(W):
            far = abs(x - 80) / 80
            pal(im, x, y, ['0b1012', '141d1c', '1d2b27', '2a3a30'], 0.75 - far * 0.9 + (0.1 if y < 50 else 0))
    for x in range(0, W, 10):
        d.line((x, 34, x, 60), fill=hx('0d1514'))
    d.line((0, 34, W, 34), fill=hx('3a4a38'))
    d.line((0, 47, W, 47), fill=hx('0d1514'))
    # 문으로 들어온 빛
    for y in range(61, H):
        k = (y - 61) / 19
        a, b = 58 - 26 * k, 102 + 26 * k
        for x in range(W):
            if a <= x <= b:
                pal(im, x, y, ['6a3a24', 'b8683a', 'f0a860', 'ffe0a0'], 0.95 - k * 0.8 - abs(x - 80) / 90)
            else:
                pal(im, x, y, ['0b1012', '17201d', '222c26'], 0.4 - k * 0.3)
    d.rectangle((54, 5, 106, 61), fill=hx('5a3a22'))
    d.rectangle((56, 7, 104, 61), fill=hx('2c1a10'))
    for y in range(8, 62):
        for x in range(58, 103):
            s = math.hypot((x - 80) * 0.9, (y - 40) * 1.3) / 40
            pal(im, x, y, ['fff6d0', 'ffe090', 'ffb868', 'f08860', 'a86878'], s)
    d.ellipse((71, 31, 89, 49), fill=hx('fffbe8'))
    for x, h, w in [(58, 9, 5), (63, 14, 6), (69, 7, 6), (87, 8, 5), (92, 16, 5), (97, 11, 6)]:  # 멀리 동네
        d.rectangle((x, 53 - h, x + w - 1, 53), fill=hx('8a4a50'))
        for q in range(53 - h + 2, 52, 3):
            d.point((x + 2, q), fill=hx('ffd890'))
    d.rectangle((58, 53, 102, 61), fill=hx('b8684a'))
    for y in range(53, 62):
        k = (y - 53) / 8
        d.line((80 - 4 - 14 * k, y, 80 + 4 + 14 * k, y), fill=hx('ffcf88'))
    d.polygon([(103, 6), (116, 0), (116, 70), (103, 61)], fill=hx('6e2a1c'))  # 열린 문짝
    d.polygon([(105, 12), (113, 9), (113, 32), (105, 32)], fill=hx('8a3a26'))
    d.polygon([(105, 37), (113, 38), (113, 60), (105, 55)], fill=hx('8a3a26'))
    d.line((103, 6, 103, 61), fill=hx('ffb868'))
    d.rectangle((106, 34, 107, 35), fill=hx('ffd890'))
    # 두 팔을 벌리고 나가는 뒷모습
    k = hx('1c1418')
    d.ellipse((77, 27, 83, 34), fill=k)
    d.polygon([(74, 35), (86, 35), (84, 50), (76, 50)], fill=k)
    d.line((75, 36, 66, 28), fill=k, width=3)
    d.line((85, 36, 94, 28), fill=k, width=3)
    d.rectangle((76, 50, 79, 61), fill=k)
    d.rectangle((81, 50, 84, 59), fill=k)
    d.line((83, 28, 84, 33), fill=hx('ffd890'))
    d.polygon([(77, 62), (84, 62), (92, 79), (74, 79)], fill=hx('3a2018'))
    # 찢어 버린 차용증
    random.seed(3)
    for i in range(16):
        x, y = random.randint(48, 112), random.randint(63, 77)
        d.rectangle((x, y, x + 1, y), fill=hx('f8ecc8'))
    d.rectangle((122, 16, 141, 41), fill=hx('d8c8a0'))
    d.rectangle((122, 16, 141, 20), fill=hx('a8281c'))
    for r in range(3):
        for c in range(4):
            x, y = 124 + c * 4, 23 + r * 6
            d.line((x, y, x + 2, y + 2), fill=hx('a8281c'))
            d.line((x + 2, y, x, y + 2), fill=hx('a8281c'))
    im.save('art/end_pay.png')


def tunnel():
    im, d = new()
    random.seed(11)
    for y in range(H):
        for x in range(W):
            v = 0.15 + y / 75 + max(0, 0.6 - math.hypot(x - 118, y - 20) / 60)
            pal(im, x, y, ['070b1c', '0c1530', '142448', '20386a', '32558c'], v * 0.75)
    for i in range(46):
        x, y = random.randint(0, W - 1), random.randint(0, 40)
        im.putpixel((x, y), hx(random.choice(['9ab8e0', 'e8f0ff', '5a78a8'])))
    d.ellipse((107, 9, 129, 31), fill=hx('f4f0d0'))
    for x, y, r in [(113, 16, 2), (121, 22, 3), (119, 13, 1)]:
        d.ellipse((x - r, y - r, x + r, y + r), fill=hx('d8d0a8'))
    # 두고 온 건물
    b = hx('0a0f1e')
    d.rectangle((14, 22, 46, 58), fill=b)
    d.rectangle((46, 32, 62, 58), fill=b)
    d.rectangle((20, 16, 26, 22), fill=b)
    d.line((36, 12, 36, 22), fill=b)
    for x in (18, 25, 32, 39):
        for y in (27, 35, 43):
            d.rectangle((x, y, x + 3, y + 3), fill=hx('182440'))
    d.rectangle((32, 43, 35, 46), fill=hx('ffb84a'))  # 아직 불 켜진 그 방
    d.point((33, 44), fill=hx('5a2a14'))
    d.rectangle((17, 50, 30, 53), fill=hx('8a2a3a'))
    for x in range(18, 30, 2):
        d.point((x, 51), fill=hx('ffb0a0'))
    # 풀밭
    for x in range(W):
        top = int(56 + 2.5 * math.sin(x * 0.05) + 1.5 * math.sin(x * 0.17))
        for y in range(top, H):
            pal(im, x, y, ['081410', '0e2018', '163024', '244a38'], 0.75 - (y - top) / 34 + max(0, 0.3 - abs(x - 105) / 90))
        if random.random() < 0.5:
            d.line((x, top - random.randint(1, 3), x, top), fill=hx('163024'))
    # 구멍과 흙
    d.ellipse((78, 61, 122, 75), fill=hx('5a3a22'))
    for i in range(70):
        a = random.random() * math.tau
        d.point((100 + 20 * math.cos(a), 68 + 6 * math.sin(a)), fill=hx(random.choice(['7a5030', '3c2616', '96683e'])))
    d.ellipse((84, 63, 116, 72), fill=hx('060406'))
    # 기어 나오는 나
    s, l = hx('2a3654'), hx('8aa8d8')
    d.polygon([(92, 69), (94, 55), (107, 55), (109, 69)], fill=s)
    d.ellipse((96, 43, 106, 54), fill=hx('d0a888'))
    d.rectangle((95, 42, 106, 46), fill=hx('1c1418'))
    d.rectangle((95, 44, 97, 50), fill=hx('1c1418'))
    d.point([(102, 48), (105, 48)], fill=hx('1c1418'))
    d.line((102, 51, 104, 51), fill=hx('7a3a30'))
    d.line((106, 44, 106, 52), fill=hx('f0d8b0'))
    d.line((94, 57, 82, 65), fill=s, width=3)
    d.line((107, 57, 120, 65), fill=s, width=3)
    d.line((107, 55, 109, 68), fill=l)
    d.rectangle((79, 65, 82, 67), fill=hx('d0a888'))
    d.rectangle((119, 65, 122, 67), fill=hx('d0a888'))
    for x, y in [(98, 50), (100, 60), (96, 63), (104, 65)]:
        d.point((x, y), fill=hx('6a4428'))
    d.line((124, 66, 133, 57), fill=hx('8a5a30'), width=1)  # 곡괭이
    d.line((129, 54, 136, 61), fill=hx('a8b0b8'), width=2)
    # 앞서 나온 생쥐
    g, gl = hx('8a8078'), hx('c8c0b0')
    d.ellipse((56, 66, 68, 73), fill=g)
    d.ellipse((64, 63, 71, 70), fill=g)
    d.ellipse((63, 60, 67, 64), fill=hx('d89a90'))
    d.point((69, 65), fill=hx('0a0a0a'))
    d.point((72, 67), fill=hx('e88a90'))
    d.line((57, 67, 64, 65), fill=gl)
    d.line([(56, 70), (51, 71), (48, 68), (44, 69)], fill=hx('d89a90'))
    d.rectangle((71, 66, 77, 70), fill=hx('f0d060'))  # 물고 있는 복권
    d.line((72, 68, 76, 68), fill=hx('c8402c'))
    im.save('art/end_tunnel.png')


def boss():
    im, d = new()
    # 유리 너머의 방
    for y in range(H):
        for x in range(W):
            v = max(0.85 - math.hypot((x - 104) / 66, (y - 42) / 54), 0.95 - math.hypot((x - 36) / 60, (y - 30) / 50))
            pal(im, x, y, ['060a0a', '0e1917', '182b26', '274338', '3c5e48'], v)
    for x in range(4, W, 12):
        for y in range(20, 50):
            if (x + y) % 2:
                d.point((x, y), fill=hx('0a1412'))
    for x, c in [(62, 'c8402c'), (76, 'd89a30'), (128, '3a78b0'), (142, '8a4ab0')]:  # 머신 네 대
        d.rectangle((x, 25, x + 10, 50), fill=hx('1a1210'))
        d.rectangle((x + 1, 27, x + 9, 38), fill=hx(c))
        d.rectangle((x + 2, 29, x + 8, 36), fill=hx('241a14'))
        for q in range(3):
            d.rectangle((x + 3 + q * 2, 31, x + 3 + q * 2, 34), fill=hx('ffe090'))
        d.line((x, 24, x + 10, 24), fill=hx(c))
    for y in range(10, 56):  # 전등 불빛
        w = 3 + (y - 10) * 0.62
        for x in range(int(104 - w), int(104 + w)):
            if 0 <= x < W and (BAYER[y % 4][x % 4] < 7 - (y - 10) / 12):
                r, g, b = im.getpixel((x, y))
                im.putpixel((x, y), (min(255, r + 62), min(255, g + 48), min(255, b + 18)))
    d.line((104, 0, 104, 6), fill=hx('0a0a0a'))
    d.polygon([(98, 10), (110, 10), (107, 6), (101, 6)], fill=hx('5a6a50'))
    d.rectangle((101, 10, 107, 11), fill=hx('fff6c8'))
    # 새로 온 사람: 테이블에 앉아 복권을 긁는다
    d.ellipse((100, 27, 108, 37), fill=hx('d8a880'))
    d.rectangle((99, 26, 108, 30), fill=hx('3a2418'))
    d.point([(102, 33), (106, 33)], fill=hx('1a1010'))
    d.line((103, 35, 105, 35), fill=hx('8a4030'))
    d.polygon([(96, 39), (112, 39), (116, 52), (92, 52)], fill=hx('b8b0a0'))
    d.line((104, 39, 104, 51), fill=hx('8a8478'))
    d.line((95, 42, 98, 50), fill=hx('d8d0c0'), width=2)
    d.line((113, 42, 109, 50), fill=hx('d8d0c0'), width=2)
    d.polygon([(82, 51), (126, 51), (132, 60), (76, 60)], fill=hx('9a6034'))
    d.line((82, 51, 126, 51), fill=hx('d89a58'))
    d.rectangle((76, 60, 132, 63), fill=hx('4a2a16'))
    d.polygon([(98, 52), (110, 52), (111, 57), (97, 57)], fill=hx('f4e8b8'))
    d.line((99, 54, 106, 54), fill=hx('c8402c'))
    d.point((108, 53), fill=hx('ffd84a'))
    # 유리 칸막이와 계산대
    for x0, w in [(126, 5), (134, 2)]:  # 유리에 비스듬히 비친 빛
        for y in range(64):
            for q in range(w):
                x = int(x0 + q + 20 - y * 0.33)
                if (x + y) % 2 and 0 <= x < W:
                    im.putpixel((x, y), tuple(min(255, c + 34) for c in im.getpixel((x, y))))
    d.rectangle((0, 64, W, 80), fill=hx('8a8a7c'))
    d.line((0, 64, W, 64), fill=hx('d8d8c4'))
    d.rectangle((0, 72, W, 80), fill=hx('4a4a42'))
    d.rectangle((92, 66, 122, 69), fill=hx('141414'))
    d.rectangle((103, 67, 116, 71), fill=hx('7aa06a'))  # 돈 구멍으로 나온 돈
    d.rectangle((104, 68, 115, 70), fill=hx('a8c890'))
    # 앞쪽: 모자와 양복을 쓴 내 뒷모습
    k, r = hx('08090c'), hx('c89a58')
    d.polygon([(0, 80), (2, 58), (20, 48), (50, 48), (70, 58), (76, 80)], fill=k)
    d.rectangle((26, 36, 45, 50), fill=k)
    d.polygon([(22, 20), (27, 10), (44, 10), (49, 20)], fill=k)
    d.ellipse((4, 18, 67, 31), fill=k)
    d.rectangle((27, 26, 44, 42), fill=k)
    d.arc((4, 18, 67, 31), 300, 60, fill=r)
    d.line((44, 10, 49, 19), fill=r)
    d.line((45, 31, 45, 46), fill=hx('8a6038'))
    d.line((50, 48, 70, 58), fill=r)
    d.line((70, 58, 76, 79), fill=hx('8a6038'))
    d.line((23, 18, 48, 18), fill=hx('2c2c34'))
    d.line((28, 47, 43, 47), fill=hx('d8d0c0'))
    im.save('art/end_boss.png')



def bet():
    im, d = new()
    random.seed(21)
    for y in range(H):
        for x in range(W):
            v = 0.2 + y / 90 + max(0, 0.55 - math.hypot(x - 80, y - 16) / 60)
            pal(im, x, y, ['0a0a1e', '141638', '26245a', '43387c', '7058a0'], v * 0.7)
    for i in range(40):
        im.putpixel((random.randint(0, W - 1), random.randint(0, 34)), hx(random.choice(['b0a8e0', 'fff0f0', '6a60a8'])))
    d.ellipse((70, 5, 90, 25), fill=hx('f8f0c8'))
    d.ellipse((74, 9, 79, 14), fill=hx('e0d4a0'))
    d.ellipse((82, 15, 86, 19), fill=hx('e0d4a0'))
    for x0, h, w in [(0, 20, 60), (40, 13, 70), (95, 22, 70)]:  # 산
        d.polygon([(x0 - 8, 56), (x0 + w // 2, 56 - h), (x0 + w + 8, 56)], fill=hx('1a1838'))
    for y in range(52, H):
        for x in range(W):
            pal(im, x, y, ['0c1018', '182420', '2a3c2c', '46543a'], 0.8 - math.hypot((x - 80) / 85, (y - 62) / 26))
    d.polygon([(34, 62), (126, 62), (140, 76), (20, 76)], fill=hx('a8863c'))  # 멍석
    for x in range(24, 138, 4):
        d.line((x + (80 - x) * 0.16, 62, x, 76), fill=hx('86682c'))
    d.line((34, 62, 126, 62), fill=hx('d0ac58'))
    for x, y, r in [(16, 40, 3), (146, 34, 3), (28, 24, 2), (134, 18, 2)]:  # 도깨비불
        d.ellipse((x - r - 2, y - r - 1, x + r + 2, y + r + 2), fill=hx('1c4a9a'))
        d.polygon([(x, y - r - 5), (x + r, y), (x - r, y)], fill=hx('48a8ff'))
        d.ellipse((x - r, y - r, x + r, y + r), fill=hx('48a8ff'))
        d.ellipse((x - 1, y - 1, x + 1, y + 1), fill=hx('e0f8ff'))
    # 도깨비: 붉은 가면 얼굴, 긴 뿔 두 개
    red, dk, li = hx('c8301c'), hx('7c1610'), hx('f05a34')
    d.polygon([(88, 70), (92, 46), (120, 46), (125, 70)], fill=hx('5a4a2a'))
    for i in range(24):
        x, y = random.randint(93, 119), random.randint(49, 67)
        d.line((x, y, x + 1, y + 2), fill=hx('80683a'))
    d.line((93, 50, 84, 60), fill=dk, width=5)
    d.line((93, 49, 84, 59), fill=red, width=3)
    d.line((119, 50, 130, 41), fill=red, width=5)
    d.rectangle((127, 36, 132, 41), fill=red)
    for x, s in [(98, -1), (114, 1)]:
        d.polygon([(x - 2, 28), (x + 2, 28), (x + s * 5, 9)], fill=hx('e8dcb0'))
        d.line((x + s * 2, 26, x + s * 5, 10), fill=hx('a8925a'))
    d.polygon([(94, 27), (118, 27), (120, 37), (112, 49), (106, 51), (100, 49), (92, 37)], fill=red)
    d.polygon([(118, 27), (120, 37), (112, 49), (108, 50), (114, 38)], fill=dk)
    d.line((96, 28, 113, 28), fill=li)
    d.polygon([(96, 32), (103, 35), (102, 37), (96, 36)], fill=hx('140808'))
    d.polygon([(116, 32), (109, 35), (110, 37), (116, 36)], fill=hx('140808'))
    d.point([(99, 35), (112, 35)], fill=hx('ffd84a'))
    d.rectangle((105, 36, 107, 40), fill=li)
    d.polygon([(98, 41), (114, 41), (110, 47), (102, 47)], fill=hx('2a0808'))
    for x in range(99, 114, 2):
        d.point((x, 41), fill=hx('fff4d8'))
    d.point([(100, 42), (112, 42), (104, 46), (108, 46)], fill=hx('fff4d8'))
    d.rectangle((90, 65, 124, 71), fill=hx('4a3c22'))
    # 나: 잔을 부딪치는 옆모습
    d.polygon([(38, 70), (42, 48), (58, 48), (62, 70)], fill=hx('b8b0a0'))
    d.line((50, 49, 50, 68), fill=hx('8a8478'))
    d.rectangle((36, 65, 66, 71), fill=hx('3a4258'))
    d.ellipse((43, 33, 57, 48), fill=hx('d8a880'))
    d.rectangle((42, 32, 55, 38), fill=hx('3a2418'))
    d.rectangle((42, 34, 45, 43), fill=hx('3a2418'))
    d.line((51, 40, 53, 40), fill=hx('1a1010'))
    d.line((55, 40, 56, 40), fill=hx('1a1010'))
    d.line((51, 44, 55, 44), fill=hx('8a3028'))
    d.point([(50, 42), (56, 42)], fill=hx('e88070'))
    d.line((57, 51, 71, 53), fill=hx('d8d0c0'), width=3)
    # 막걸리 잔
    for x in (72, 80):
        d.rectangle((x, 51, x + 6, 55), fill=hx('d8a83c'))
        d.rectangle((x, 51, x + 6, 51), fill=hx('fffbe8'))
    d.point([(78, 47), (80, 45), (77, 45), (81, 48)], fill=hx('fffbe8'))
    d.rectangle((72, 66, 83, 72), fill=hx('d8a83c'))
    d.ellipse((72, 63, 83, 68), fill=hx('fffbe8'))
    d.arc((70, 58, 85, 72), 180, 360, fill=hx('a87820'))
    for x, y in [(66, 72), (69, 74), (88, 73), (91, 74), (95, 73), (62, 74), (99, 75)]:  # 엽전
        d.rectangle((x, y, x + 2, y + 1), fill=hx('f0c850'))
        d.point((x + 1, y), fill=hx('8a6420'))
    # 타 버리는 차용증
    d.polygon([(127, 26), (135, 24), (137, 34), (129, 36)], fill=hx('f0e4c0'))
    d.line((130, 28, 134, 27), fill=hx('c8402c'))
    d.polygon([(128, 27), (131, 16), (133, 21), (136, 15), (137, 26)], fill=hx('48a8ff'))
    d.polygon([(131, 26), (133, 21), (135, 25)], fill=hx('e0f8ff'))
    im.save('art/end_bet.png')


pay()
tunnel()
boss()
bet()
