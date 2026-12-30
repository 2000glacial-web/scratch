"""벽, 바닥, 나무, 쇠 무늬를 만든다. 실행: python3 tools/textures.py"""
import numpy as np, os
from PIL import Image, ImageFilter
R = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art')

def noise(w, h, cells, seed=0, sy=None):
    """가로세로로 이어지는 부드러운 무늬"""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w)); amp = 1.0; tot = 0
    cy = sy or cells
    for o in range(4):
        cx2, cy2 = cells * 2**o, cy * 2**o
        g = r.random((cy2, cx2))
        x = np.arange(w) / w * cx2; y = np.arange(h) / h * cy2
        x0 = x.astype(int); y0 = y.astype(int)
        fx = x - x0; fy = (y - y0)[:, None]
        fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
        a = g[y0 % cy2][:, x0 % cx2]; b = g[y0 % cy2][:, (x0 + 1) % cx2]
        c = g[(y0 + 1) % cy2][:, x0 % cx2]; d = g[(y0 + 1) % cy2][:, (x0 + 1) % cx2]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp; amp *= 0.55
    return out / tot

def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t

def col(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

def save(a, name):
    a = a + R.normal(0, 3.0, a.shape[:2])[..., None]
    Image.fromarray(np.clip(a, 0, 255).astype('uint8')).save(f'{OUT}/{name}.png')

def full(h, w, c):
    return np.ones((h, w, 1)) * col(c)

# 벽: 위는 얼룩진 회벽, 아래는 때 낀 초록 타일, 녹물 자국
W = 256
n1, n2 = noise(W, W, 4, 1), noise(W, W, 9, 2)
wall = mix(full(W, W, '8d8468'), full(W, W, '5d5a48'), (n1 - .35) * 2.4)
wall = mix(wall, full(W, W, '3a3a30'), (n2 - .6) * 5)
yy, xx = np.mgrid[0:W, 0:W]
t0 = 134
tile = mix(full(W, W, '4f7a68'), full(W, W, '2f5247'), (n1 - .3) * 2)
ids = (yy - t0) // 20 * 31 + xx // 32 * 7
tile = tile * (0.86 + 0.28 * np.random.default_rng(3).random(4096)[ids % 4096])[..., None]
grout = ((yy - t0) % 20 < 2) | (xx % 32 < 2)
tile[grout] = col('1d2a26')
hl = ((yy - t0) % 20 == 2) & ~(xx % 32 < 2)
tile[hl] = tile[hl] * 1.35
gone = (noise(W, W, 6, 5) > .69)
tile[gone] = mix(full(W, W, '6a614c'), full(W, W, '3f3a2e'), n2)[gone]
wall[t0:] = tile[t0:]
wall[t0 - 7:t0] = col('2a2620'); wall[t0 - 7] = col('5b5343')
streak = noise(W, W, 26, 8, 2)
rust = np.clip((streak - .6) * 6, 0, 1) * np.clip((yy - 20) / 120, 0, 1)
wall = mix(wall, full(W, W, '6b3a1c'), rust * .75)
wall *= (1 - .45 * np.clip((yy - 200) / 56, 0, 1))[..., None]
save(wall, 'wall')

# 바닥: 닳은 바둑판 장판
n1, n2 = noise(W, W, 5, 11), noise(W, W, 14, 12)
chk = ((xx // 64 + yy // 64) % 2)
fl = mix(full(W, W, '5a4d3d'), full(W, W, '2b2f2c'), chk.astype(float))
fl = mix(fl, full(W, W, '1d1a16'), (n1 - .45) * 2.6)
fl = mix(fl, full(W, W, '7a6d58'), (n2 - .66) * 4)
fl[(xx % 64 < 1) | (yy % 64 < 1)] = col('121110')
save(fl, 'floor')

# 나무 테이블: 널빤지와 손때
W2, H2 = 384, 192
yy, xx = np.mgrid[0:H2, 0:W2]
g = noise(W2, H2, 3, 21, 40)
plank = yy // 32
off = np.array([.1, -.06, .04, -.1, .08, 0])[plank]
wood = mix(full(H2, W2, '4a2a18'), full(H2, W2, '8a5530'), g * 1.5 - .3 + off)
wood = mix(wood, full(H2, W2, '2a1710'), (noise(W2, H2, 6, 22, 60) - .62) * 5)
wood[(yy % 32) == 0] = col('150c08'); wood[(yy % 32) == 1] *= 1.25
cx, cy = 300, 60
ring = np.abs(np.hypot(xx - cx, yy - cy) - 17) < 1.6
wood[ring] *= .6
sc = R.integers(0, W2, 26)
for i in range(26):
    y = R.integers(4, H2 - 4); L = R.integers(8, 40); x = sc[i]
    for k in range(L):
        wood[min(H2 - 1, y + k // 9), (x + k) % W2] *= 1.5
save(wood, 'wood')

# 칠한 쇠: 색마다 칠이 벗겨지고 녹이 비친다
S = 128
for name, c, d in [('red', 'a3262a', '6d1519'), ('green', '2f6d50', '1b4433'), ('amber', 'c98a1e', '8a5a10'), ('blue', '2a5f86', '173b57'), ('gray', '6f6d68', '45443f'), ('dark', '2e2c2b', '1b1a1a')]:
    k = len(name) * 13 + ord(name[0])
    a, b = noise(S, S, 3, k), noise(S, S, 9, k + 1)
    m = mix(full(S, S, c), full(S, S, d), (a - .3) * 1.7)
    chip = noise(S, S, 11, k + 2)
    yy, xx = np.mgrid[0:S, 0:S]
    edge = np.minimum(np.minimum(xx, S - 1 - xx), np.minimum(yy, S - 1 - yy))
    lim = .79
    m = mix(m, full(S, S, '5a3018'), (chip - lim + .035) * 40)
    m = mix(m, full(S, S, '8b8780'), (chip - lim - .02) * 40)
    st = noise(S, S, 18, k + 3, 2)
    m = mix(m, full(S, S, '4a2712'), (st - .6) * 4 * (yy / S))
    save(m, name)

# 녹슨 쇠와 문
a, b = noise(S, S, 4, 91), noise(S, S, 12, 92)
rust = mix(full(S, S, '5b4a3d'), full(S, S, '7a3d1b'), (a - .3) * 2.2)
rust = mix(rust, full(S, S, '2a1c15'), (b - .55) * 4)
save(rust, 'rust')

# 거칠기: 밝을수록 거칠다
rough = np.clip(.35 + .75 * noise(S, S, 7, 55), 0, 1)
Image.fromarray((rough * 255).astype('uint8')).save(f'{OUT}/rough.png')
