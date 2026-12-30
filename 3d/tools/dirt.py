"""땅굴 벽 무늬 art/dirt.png. 실행: python3 tools/dirt.py"""
import random
from PIL import Image
random.seed(4)
N = 128
C = [(52, 33, 20), (74, 48, 29), (95, 63, 38), (118, 82, 50)]
g = [[random.random() for _ in range(16)] for _ in range(16)]
im = Image.new('RGB', (N, N))
for y in range(N):
    for x in range(N):
        a, b = x // 8, y // 8
        u, v = (x % 8) / 8, (y % 8) / 8
        s = (g[b][a] * (1 - u) + g[b][(a + 1) % 16] * u) * (1 - v) + (g[(b + 1) % 16][a] * (1 - u) + g[(b + 1) % 16][(a + 1) % 16] * u) * v
        im.putpixel((x, y), C[max(0, min(3, int(s * 3.4 + random.random() * 1.1 - 0.3)))])
for _ in range(46):  # 자갈
    x, y, r = random.randrange(N), random.randrange(N), random.randint(1, 4)
    for q in range(-r, r + 1):
        for p in range(-r, r + 1):
            if p * p + q * q <= r * r:
                im.putpixel(((x + p) % N, (y + q) % N), (128, 114, 96) if p + q < 0 else (80, 70, 58))
im.save('art/dirt.png')
