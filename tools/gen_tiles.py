"""Build the field atlas from the 8×4 sheet supplied in the Gemini project.

Run with Python and Pillow. The source is 512×288 pixels. Each logical cell
keeps its original meaning, with additional edge tiles selected at runtime.
"""
from math import hypot, sqrt
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps


ROOT = Path(__file__).resolve().parents[1]
SIZE = 48
COLUMNS = 8
CHARS = ".,=T~WRDF#:rA-|SI^BsGKc*tXCPOnLw"
CONNECTED = "=C~Br"
OBJECT_SPRITES = {
    "T": "T",
    "D": "D",
    "-": "dash",
    "|": "guard",
    "^": "pine",
    "K": "K",
    "*": "crystal",
    "P": "P",
    "n": "n",
    "L": "L",
}
NORTH, EAST, SOUTH, WEST = 1, 2, 4, 8
DIRECTIONS = (
    (NORTH, (24, -1)),
    (EAST, (48, 24)),
    (SOUTH, (24, 48)),
    (WEST, (-1, 24)),
)


def extract(sheet: Image.Image, index: int) -> Image.Image:
    x = index % COLUMNS * 64
    y = index // COLUMNS * 72
    return sheet.crop((x, y, x + 64, y + 72))


def scale(image: Image.Image) -> Image.Image:
    return image.resize((SIZE, SIZE), Image.Resampling.NEAREST)


def smooth_edges(image: Image.Image) -> Image.Image:
    """Match opposing edges on surfaces that repeat in both directions."""
    image = image.copy()
    pixels = image.load()
    for axis in (0, 1):
        for length in range(SIZE):
            for offset in range(4):
                a = (offset, length)
                b = (SIZE - 1 - offset, length)
                if axis:
                    a, b = a[::-1], b[::-1]
                left, right = pixels[a], pixels[b]
                blend = (4 - offset) / 8
                pixels[a] = tuple(round(x * (1 - blend) + y * blend) for x, y in zip(left, right))
                pixels[b] = tuple(round(y * (1 - blend) + x * blend) for x, y in zip(left, right))
    return image


def path(tile: dict[str, Image.Image], dirt: Image.Image, connected: int) -> Image.Image:
    canvas = tile["."].copy()
    trail = Image.new("L", (SIZE, SIZE))
    edges = ImageDraw.Draw(trail)
    edges.ellipse((7, 7, 40, 40), fill=255)
    for side, (x, y) in DIRECTIONS:
        if not connected & side:
            continue
        if side in (NORTH, SOUTH):
            edges.rectangle((7, min(y, 23), 40, max(y, 24)), fill=255)
        else:
            edges.rectangle((min(x, 23), 7, max(x, 24), 40), fill=255)
    # Soften the junctions while retaining hard pixel edges.
    trail = trail.filter(ImageFilter.MedianFilter(5))
    shade = ImageOps.colorize(canvas.convert("L"), "#334521", "#959e53")
    canvas.paste(shade, mask=trail.filter(ImageFilter.MaxFilter(5)))
    canvas.paste(dirt, mask=trail)
    return canvas


def trim(base: Image.Image, strip: Image.Image, connected: int) -> Image.Image:
    """Add a border to the outside of a carpet or dock."""
    sides = (
        (WEST, strip, (0, 0)),
        (EAST, ImageOps.mirror(strip), (SIZE - strip.width, 0)),
        (NORTH, strip.transpose(Image.Transpose.ROTATE_270), (0, 0)),
        (SOUTH, strip.transpose(Image.Transpose.ROTATE_90), (0, SIZE - strip.width)),
    )
    result = base.copy()
    for direction, border, position in sides:
        if not connected & direction:
            result.paste(border, position)
    return result


def shore(water: Image.Image, connected: int) -> Image.Image:
    result = water.copy()
    draw = ImageDraw.Draw(result)
    for side, _ in DIRECTIONS:
        if connected & side:
            continue
        for i in range(SIZE):
            thickness = 1 + (i // 5 + i // 11) % 2
            end = thickness + (i // 3) % 2
            match side:
                case 1:
                    coast, foam = (i, 0, i, thickness), (i, end + 1)
                case 2:
                    coast, foam = (SIZE - end, i, SIZE - 1, i), (SIZE - end - 1, i)
                case 4:
                    coast, foam = (i, SIZE - end, i, SIZE - 1), (i, SIZE - end - 1)
                case _:
                    coast, foam = (0, i, thickness, i), (end + 1, i)
            draw.line(coast, fill="#356b82")
            if i % 6 < 3:
                draw.point(foam, fill="#75acb7")
    return result


def rail(bed: Image.Image, connected: int) -> Image.Image:
    """Render the track from edge to edge, with rounded corner pieces."""
    result = bed.copy()
    draw = ImageDraw.Draw(result)
    center = (24, 24)
    arms = [p for side, p in DIRECTIONS if connected & side]
    if len(arms) <= 1:
        arms = [arms[0] if arms else (24, -1), center]
    if len(arms) == 2:
        a, b = arms
        samples = []
        for i in range(49):
            t = i / 48
            samples.append(tuple((1 - t)**2 * p + 2 * t * (1 - t) * c + t**2 * q
                                 for p, c, q in zip(a, center, b)))
        branches = [samples]
    else:
        branches = [[(24 + (x - 24) * i / 24, 24 + (y - 24) * i / 24)
                     for i in range(25)] for x, y in arms]
    for samples in branches:
        left, right = [], []
        distance = 0.0
        next_tie = 2.5
        for i, (x, y) in enumerate(samples):
            p, q = samples[max(i - 1, 0)], samples[min(i + 1, len(samples) - 1)]
            dx, dy = q[0] - p[0], q[1] - p[1]
            length = sqrt(dx * dx + dy * dy) or 1
            nx, ny = -dy / length, dx / length
            left.append((round(x + nx * 8), round(y + ny * 8)))
            right.append((round(x - nx * 8), round(y - ny * 8)))
            if i:
                distance += hypot(x - p0[0], y - p0[1])
            if distance >= next_tie:
                tie = (round(x + nx * 13), round(y + ny * 13),
                       round(x - nx * 13), round(y - ny * 13))
                draw.line(tie, fill="#4a2d20", width=5)
                draw.line(tie, fill="#92704b", width=2)
                next_tie += 7.5
            p0 = (x, y)
        for points in (left, right):
            draw.line(points, fill="#463931", width=5)
            draw.line(points, fill="#b7a892", width=2)
    return result


def main() -> None:
    folder = ROOT / "assets" / "tiles"
    sheet = Image.open(folder / "source" / "sheet.png").convert("RGB")
    if sheet.size != (512, 288):
        raise ValueError(f"Expected a 512×288 reference sheet, got {sheet.size}")
    original = {symbol: extract(sheet, index) for index, symbol in enumerate(CHARS)}
    tiles = {symbol: scale(image) for symbol, image in original.items()}
    # Crop the interior of the source asphalt, whose shoulders are vertical.
    tiles["A"] = smooth_edges(scale(original["A"].crop((9, 1, 56, 71))))
    # Crop outer dark plank borders from wooden floor (F) so rows don't show thick repeating seams.
    tiles["F"] = scale(original["F"].crop((4, 6, 60, 66)))
    for symbol in ".,~SscFt":
        tiles[symbol] = smooth_edges(tiles[symbol])
    # The source has a light frame around the ice. Keep its interior texture.
    tiles["I"] = smooth_edges(scale(original["I"].crop((3, 3, 61, 69))))
    # Regrade glaring white marble stone (t) into cohesive dark slate flagstones.
    t_gray = original["t"].crop((2, 2, 62, 70)).convert("L")
    t_recolored = ImageOps.colorize(t_gray, "#2d2536", "#665c72")
    tiles["t"] = smooth_edges(scale(t_recolored))
    # Replace glaring white diamond wall (w) with a seamless warm dark timber-and-stone interior wall.
    wall = Image.new("RGB", (SIZE, SIZE), "#3e302c")
    wd = ImageDraw.Draw(wall)
    # Recessed alternating wood/plaster panels that tile cleanly in all 4 directions
    wd.rectangle((0, 0, SIZE - 1, SIZE - 1), fill="#42332e")
    wd.rectangle((0, 0, SIZE - 1, 3), fill="#2d211f")
    wd.rectangle((0, 4, SIZE - 1, 5), fill="#604a40")
    wd.rectangle((0, SIZE - 6, SIZE - 1, SIZE - 5), fill="#604a40")
    wd.rectangle((0, SIZE - 4, SIZE - 1, SIZE - 1), fill="#2d211f")
    for px0 in (2, 26):
        wd.rectangle((px0, 8, px0 + 19, SIZE - 9), fill="#514039", outline="#2f2320", width=1)
        wd.rectangle((px0 + 2, 10, px0 + 17, SIZE - 11), fill="#5b4941", outline="#6c564b", width=1)
        # Subtle wood grain lines
        for gy in (15, 22, 29):
            wd.line((px0 + 4, gy, px0 + 15, gy), fill="#4d3d36")
    # Vertical seam trims
    for sx in (0, 24, SIZE - 1):
        wd.line((sx, 0, sx, SIZE - 1), fill="#2c201d")
    tiles["w"] = smooth_edges(wall)
    dirt = smooth_edges(scale(original["="].crop((9, 1, 55, 71))))
    carpet = smooth_edges(scale(original["C"].crop((14, 0, 51, 72))))
    gold = tiles["C"].crop((0, 0, 8, SIZE))
    deck = smooth_edges(scale(original["B"].crop((5, 24, 60, 48))))
    railing = scale(original["B"]).crop((0, 15, 48, 22)).transpose(Image.Transpose.ROTATE_90)
    build_variant = {
        "=": lambda mask: path(tiles, dirt, mask),
        "C": lambda mask: trim(carpet, gold, mask),
        "~": lambda mask: shore(tiles["~"], mask),
        "B": lambda mask: trim(deck, railing, mask),
        "r": lambda mask: rail(tiles[":"], mask),
    }
    # Replace object/overlay cells with their transparent sprites so no baked backgrounds remain.
    objects_dir = ROOT / "assets" / "objects"
    for symbol, obj_key in OBJECT_SPRITES.items():
        obj_img = Image.open(objects_dir / f"{obj_key}.png").convert("RGBA")
        if obj_img.size != (SIZE, SIZE):
            obj_img = obj_img.resize((SIZE, SIZE), Image.Resampling.NEAREST)
        tiles[symbol] = obj_img
    entries = [tiles[c] for c in CHARS]
    entries.extend(build_variant[c](mask) for c in CONNECTED for mask in range(16))
    atlas = Image.new("RGBA", (SIZE * COLUMNS, SIZE * ((len(entries) + COLUMNS - 1) // COLUMNS)), (0, 0, 0, 0))
    for index, tile in enumerate(entries):
        tile_rgba = tile.convert("RGBA")
        atlas.paste(tile_rgba, (index % COLUMNS * SIZE, index // COLUMNS * SIZE))
    atlas.save(folder / "tiles.png", optimize=True)
    print(f"{len(CHARS)} base tiles, {len(entries) - len(CHARS)} connected variants")


if __name__ == "__main__":
    main()
