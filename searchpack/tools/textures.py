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

# 벽: 위는 색 바랜 회벽, 아래는 파란 타일
W = 256
n1, n2 = noise(W, W, 4, 1), noise(W, W, 9, 2)
wall = mix(full(W, W, '6f7fa8'), full(W, W, '4a587f'), (n1 - .35) * 2.4)
wall = mix(wall, full(W, W, '2c3350'), (n2 - .62) * 5)
yy, xx = np.mgrid[0:W, 0:W]
t0 = 134
tile = mix(full(W, W, '2f55b4'), full(W, W, '1d3478'), (n1 - .3) * 2)
ids = (yy - t0) // 20 * 31 + xx // 32 * 7
tile = tile * (0.86 + 0.28 * np.random.default_rng(3).random(4096)[ids % 4096])[..., None]
tile[((yy - t0) % 20 < 2) | (xx % 32 < 2)] = col('141c3a')
hl = ((yy - t0) % 20 == 2) & ~(xx % 32 < 2)
tile[hl] = tile[hl] * 1.3
wall[t0:] = tile[t0:]
wall[t0 - 7:t0] = col('c9962a'); wall[t0 - 7] = col('e9c05a'); wall[t0 - 1] = col('3a2a10')
save(wall, 'wall')
# 진열대의 노란 칠
S = 128
a, b = noise(S, S, 3, 31), noise(S, S, 11, 32)
m = mix(full(S, S, 'f2b81f'), full(S, S, 'c98a12'), (a - .3) * 1.5)
m = mix(m, full(S, S, '7a4a18'), (b - .77) * 30)
save(m, 'yellow')
a = noise(S, S, 4, 41)
save(mix(full(S, S, 'f1ead6'), full(S, S, 'c8bda0'), (a - .35) * 1.8), 'paper')
# 타공판: 검은 판에 작은 구멍이 줄지어 뚫려 있다
S = 256
g = noise(S, S, 5, 51)
m = mix(full(S, S, '2b2e38'), full(S, S, '1c1e27'), (g - .3) * 1.6)
yy, xx = np.mgrid[0:S, 0:S]
r = np.hypot((xx % 32) - 15.5, (yy % 32) - 15.5)
m[r < 7.2] = col('4a4f5e')   # 구멍 아래쪽 모서리에 빛이 걸린다
r2 = np.hypot((xx % 32) - 15.5, (yy % 32) - 14.3)
m[(r < 7.2) & (r2 < 6.8)] = col('040508')
save(m, 'peg')
