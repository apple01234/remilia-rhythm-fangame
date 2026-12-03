"""임시 픽셀 타일셋을 만든다: assets/tiles/tiles.png (48x48 타일, 8열 x 4행).
타일 문자와 순서는 scenes/field/tiles.gd의 TILES와 같아야 한다.
사용법: python3 tools/gen_tiles.py
"""
import random
from PIL import Image, ImageDraw

T = 48
COLS = 8
rng = random.Random(7)


def noise(d, base, var, n=140, size=2):
    d.rectangle([0, 0, T - 1, T - 1], fill=base)
    for _ in range(n):
        x, y = rng.randrange(T), rng.randrange(T)
        k = rng.randint(-var, var)
        c = tuple(max(0, min(255, v + k)) for v in base)
        d.rectangle([x, y, x + size - 1, y + size - 1], fill=c)


def bricks(d, base, mortar, h=8, w=16):
    d.rectangle([0, 0, T - 1, T - 1], fill=mortar)
    for row in range(T // h):
        off = (w // 2) if row % 2 else 0
        for col in range(-1, T // w + 1):
            x0 = col * w + off + 1
            y0 = row * h + 1
            k = rng.randint(-12, 12)
            c = tuple(max(0, min(255, v + k)) for v in base)
            d.rectangle([x0, y0, x0 + w - 3, y0 + h - 3], fill=c)


def planks(d, base, line):
    d.rectangle([0, 0, T - 1, T - 1], fill=base)
    for y in range(0, T, 12):
        d.line([0, y, T, y], fill=line)
        x = rng.randrange(8, 40)
        d.line([x, y, x, y + 11], fill=line)


def tile_grass(d): noise(d, (74, 138, 60), 14)
def tile_flowers(d):
    noise(d, (74, 138, 60), 14)
    for _ in range(6):
        x, y = rng.randrange(4, 44), rng.randrange(4, 44)
        c = rng.choice([(240, 90, 110), (250, 230, 120), (250, 250, 250)])
        d.rectangle([x, y, x + 2, y + 2], fill=c)
def tile_path(d): noise(d, (200, 164, 106), 16)
def tile_tree(d):
    noise(d, (60, 120, 50), 10)
    d.rectangle([21, 30, 27, 46], fill=(100, 64, 34))
    d.ellipse([6, 2, 42, 36], fill=(31, 92, 40))
    d.ellipse([12, 6, 30, 22], fill=(48, 120, 56))
def tile_water(d):
    noise(d, (47, 111, 176), 10, 80)
    for y in (10, 26, 40):
        x = rng.randrange(4, 30)
        d.line([x, y, x + 12, y], fill=(150, 200, 240), width=2)
def tile_wall(d): bricks(d, (150, 60, 66), (90, 40, 44))
def tile_roof(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(120, 30, 45))
    for y in range(0, T, 8):
        d.line([0, y, T, y], fill=(80, 20, 30), width=2)
def tile_door(d):
    tile_wall(d)
    d.rectangle([10, 6, 37, 47], fill=(70, 40, 24))
    d.rectangle([13, 9, 34, 47], fill=(110, 66, 36))
    d.rectangle([29, 26, 31, 29], fill=(240, 200, 80))
def tile_wood(d): planks(d, (176, 126, 78), (130, 88, 52))
def tile_rock(d):
    noise(d, (88, 80, 76), 18, 200, 3)
    d.line([0, 0, T, 0], fill=(60, 54, 50), width=3)
def tile_mine(d): noise(d, (120, 100, 82), 14)
def tile_rail(d):
    noise(d, (120, 100, 82), 14)
    for x in range(0, T, 12):
        d.rectangle([x, 4, x + 6, 44], fill=(96, 66, 40))
    d.line([0, 14, T, 14], fill=(170, 170, 180), width=3)
    d.line([0, 34, T, 34], fill=(170, 170, 180), width=3)
def tile_asphalt(d): noise(d, (62, 62, 68), 8, 200, 1)
def tile_lane(d):
    tile_asphalt(d)
    d.rectangle([4, 21, 28, 26], fill=(240, 220, 90))
def tile_rail_guard(d):
    tile_asphalt(d)
    d.rectangle([0, 18, T - 1, 30], fill=(190, 190, 196))
    d.rectangle([0, 22, T - 1, 25], fill=(140, 140, 150))
    for x in (6, 30):
        d.rectangle([x, 14, x + 4, 40], fill=(110, 110, 120))
def tile_snow(d): noise(d, (232, 238, 246), 8)
def tile_ice(d):
    noise(d, (170, 214, 240), 8, 60)
    d.line([6, 40, 40, 6], fill=(235, 248, 255), width=2)
    d.line([20, 44, 44, 20], fill=(210, 236, 250), width=1)
def tile_pine(d):
    noise(d, (232, 238, 246), 8)
    d.rectangle([21, 34, 27, 46], fill=(90, 60, 40))
    d.polygon([(24, 2), (6, 36), (42, 36)], fill=(40, 96, 80))
    d.polygon([(24, 2), (14, 20), (34, 20)], fill=(240, 246, 250))
def tile_bridge(d):
    noise(d, (47, 111, 176), 10, 60)
    d.rectangle([0, 4, T - 1, 43], fill=(150, 104, 60))
    for x in range(0, T, 8):
        d.line([x, 4, x, 43], fill=(110, 74, 40))
def tile_sand(d): noise(d, (224, 206, 150), 12)
def tile_gold(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(206, 168, 72))
    d.rectangle([0, 0, 23, 23], fill=(222, 186, 90))
    d.rectangle([24, 24, 47, 47], fill=(222, 186, 90))
def tile_stall(d):
    tile_gold(d)
    d.rectangle([2, 4, 45, 18], fill=(200, 50, 60))
    for x in range(2, 46, 10):
        d.rectangle([x, 4, x + 4, 18], fill=(250, 240, 230))
    d.rectangle([4, 20, 43, 44], fill=(140, 90, 50))
def tile_cave(d): noise(d, (70, 56, 92), 12)
def tile_crystal(d):
    noise(d, (70, 56, 92), 12)
    d.polygon([(24, 2), (12, 30), (24, 46), (36, 30)], fill=(120, 220, 240))
    d.polygon([(24, 2), (18, 28), (24, 40)], fill=(210, 250, 255))
def tile_marble(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(214, 214, 222))
    d.rectangle([0, 0, T - 1, T - 1], outline=(180, 180, 192))
    d.line([8, 12, 30, 30], fill=(196, 196, 206))
def tile_castle(d): bricks(d, (46, 30, 40), (24, 14, 20), 12, 24)
def tile_carpet(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(150, 20, 36))
    d.line([4, 0, 4, T], fill=(220, 180, 70), width=2)
    d.line([43, 0, 43, T], fill=(220, 180, 70), width=2)
def tile_pillar(d):
    tile_carpet(d)
    d.rectangle([12, 0, 35, 47], fill=(70, 50, 60))
    d.rectangle([16, 0, 20, 47], fill=(110, 86, 96))
def tile_void(d): d.rectangle([0, 0, T - 1, T - 1], fill=(10, 6, 10))
def tile_table(d):
    tile_wood(d)
    d.rectangle([3, 8, 44, 40], fill=(110, 66, 36))
    d.rectangle([3, 8, 44, 14], fill=(140, 90, 50))
def tile_stairs(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(120, 110, 104))
    for y in range(0, T, 8):
        d.rectangle([0, y, T - 1, y + 3], fill=(160, 150, 140))
def tile_wallpaper(d):
    d.rectangle([0, 0, T - 1, T - 1], fill=(200, 170, 140))
    for x in range(0, T, 12):
        d.line([x, 0, x, T], fill=(184, 150, 120), width=3)
    d.rectangle([0, 38, T - 1, 47], fill=(120, 80, 50))

TILES = [tile_grass, tile_flowers, tile_path, tile_tree, tile_water, tile_wall, tile_roof, tile_door,
         tile_wood, tile_rock, tile_mine, tile_rail, tile_asphalt, tile_lane, tile_rail_guard, tile_snow,
         tile_ice, tile_pine, tile_bridge, tile_sand, tile_gold, tile_stall, tile_cave, tile_crystal,
         tile_marble, tile_castle, tile_carpet, tile_pillar, tile_void, tile_table, tile_stairs, tile_wallpaper]

img = Image.new("RGB", (T * COLS, T * ((len(TILES) + COLS - 1) // COLS)))
for i, f in enumerate(TILES):
    tile = Image.new("RGB", (T, T))
    f(ImageDraw.Draw(tile))
    img.paste(tile, ((i % COLS) * T, (i // COLS) * T))
img.save("assets/tiles/tiles.png")
print("tiles:", len(TILES))
