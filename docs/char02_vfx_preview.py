"""Render a looping, effects-only comparison of the proposed char02 skills."""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


W, H = 320, 216
FPS = 24
GOLD = (255, 187, 84)
MINT = (85, 255, 206)
EMBER = (255, 107, 64)
IVORY = (255, 244, 196)

SKILLS = [
    ("Q", "FLYING KICK", "Heel streak / contact", GOLD),
    ("W", "HURRICANE KICK", "One accent per kick rotation", MINT),
    ("E", "INSIDE CRESCENT", "Inward vertical arc", MINT),
    ("R", "FLYING KNEE PUNCH", "Knee / heavy punch", EMBER),
    ("D", "PUNCH COMBO", "Left / right / left / right", IVORY),
    ("F", "PUNCH TO ELBOW", "Punches / elbow / follow-ups", GOLD),
]

# VFX cues estimated from the 30 fps source joint samples. These time the
# preview only. They are not combat hit events or animation markers.
BEATS = {
    "Q": (0.46,),
    "W": (0.12, 0.58, 1.04, 1.50),
    "E": (1.37,),
    "R": (0.60, 0.80, 1.43),
    "D": (0.60, 0.83, 1.07, 1.33),
    "F": (0.57, 1.90, 2.10, 2.30, 2.50, 2.87, 3.50, 3.90, 4.33),
}
CLIP_END = {"Q": 1.50, "W": 1.83, "E": 2.67, "R": 2.67, "D": 2.20, "F": 5.00}


def font(size):
    return ImageFont.truetype("segoeui.ttf", size)


TITLE, LABEL, SMALL = font(24), font(15), font(12)


def ribbon(draw, points, width, color, opacity):
    """Draw a sweep that tapers from its bright leading edge to its tail."""
    for i, (a, b) in enumerate(zip(points, points[1:])):
        fraction = (i + 1) / (len(points) - 1)
        thickness = max(1, round(width * fraction ** 0.7))
        alpha = round(255 * opacity * fraction ** 0.55)
        draw.line((a, b), fill=(*color, alpha), width=thickness)
        if thickness >= 4:
            draw.line((a, b), fill=(255, 255, 236, alpha), width=max(1, thickness // 4))


def sweep(draw, center, radii, rotation, start, span, age, duration, color, width):
    if not 0 <= age < duration + 0.24:
        return
    progress = min(1, age / duration)
    if progress <= 0:
        return
    fade = max(0, 1 - max(0, age - duration) / 0.24)
    tail = max(0, progress - 0.68)
    points = []
    for index in range(41):
        angle = start + span * (tail + (progress - tail) * index / 40)
        x, y = radii[0] * math.cos(angle), radii[1] * math.sin(angle)
        points.append((
            center[0] + x * math.cos(rotation) - y * math.sin(rotation),
            center[1] + x * math.sin(rotation) + y * math.cos(rotation),
        ))
    ribbon(draw, points, width, color, fade)


def streak(draw, start, end, age, duration, color, width):
    if not 0 <= age < duration + 0.14:
        return
    head = min(1, age / duration)
    tail = max(0, head - 0.70)
    points = []
    for i in range(21):
        u = tail + (head - tail) * i / 20
        points.append(tuple(a + (b - a) * u for a, b in zip(start, end)))
    ribbon(draw, points, width, color, 1 - max(0, age - duration) / 0.14)


def impact(draw, x, y, age, size, color):
    if not 0 <= age < 0.28:
        return
    u = age / 0.28
    alpha = int(255 * (1 - u) ** 1.8)
    for i in range(10):
        angle = i * math.tau / 10 + 0.15
        ray = size * (0.7 + (i % 4) * 0.21)
        dx, dy = math.cos(angle), math.sin(angle)
        inner = size * u * 0.62
        outer = inner + ray * (1 - 0.55 * u)
        draw.polygon([
            (x + dx * inner, y + dy * inner),
            (x + dx * (inner + 4) - dy * 2, y + dy * (inner + 4) + dx * 2),
            (x + dx * outer, y + dy * outer),
        ], fill=(*color, alpha))
    core = max(0, size * 0.24 * (1 - 2 * u))
    draw.ellipse((x-core, y-core, x+core, y+core), fill=(255, 255, 232, alpha))


def effects(draw, slot, t):
    if slot == "Q":
        for offset in [-9, 0, 7]:
            streak(draw, (64, 147 + offset), (225, 106 + offset), t-0.12, 0.34, IVORY, 8 if not offset else 3)
        impact(draw, 225, 106, t-0.46, 29, GOLD)
    elif slot == "W":
        if t <= CLIP_END["W"]:
            angle = -(t - BEATS["W"][0]) * math.tau / 0.46
            points = [(156 + 88*math.cos(angle + 2.45*(1-i/32)),
                       116 + 27*math.sin(angle + 2.45*(1-i/32))) for i in range(33)]
            ribbon(draw, points, 10, MINT, min(1, t / 0.1, (CLIP_END["W"] - t) / 0.12))
        for beat in BEATS["W"]:
            impact(draw, 244, 116, t-beat, 19, MINT)
    elif slot == "E":
        sweep(draw, (155, 114), (75, 58), -0.28, 1.22, -2.65, t-1.09, 0.40, MINT, 12)
        impact(draw, 224, 91, t-BEATS["E"][0], 15, MINT)
    elif slot == "R":
        knee, punch, finish = BEATS["R"]
        streak(draw, (106, 150), (184, 110), t-knee+0.19, 0.19, GOLD, 6)
        impact(draw, 184, 110, t-knee, 16, GOLD)
        streak(draw, (143, 114), (220, 103), t-punch+0.14, 0.14, EMBER, 5)
        impact(draw, 220, 103, t-punch, 21, EMBER)
        streak(draw, (130, 116), (229, 96), t-finish+0.19, 0.19, EMBER, 8)
        impact(draw, 229, 96, t-finish, 36, EMBER)
        sweep(draw, (222, 157), (54, 14), 0, 0, math.tau, t-finish, 0.20, EMBER, 3)
    elif slot == "D":
        for index, beat in enumerate(BEATS["D"]):
            x, y = (213, 113) if index % 2 == 0 else (231, 101)
            streak(draw, (148, y+5), (x, y), t-beat+0.11, 0.11, IVORY, 4)
            impact(draw, x, y, t-beat, 24 if index == 3 else 16, GOLD)
    else:
        for index, beat in enumerate(BEATS["F"]):
            if index == 6:
                sweep(draw, (169, 117), (59, 27), -0.45, 1.5, -2.35, t-beat+0.19, 0.19, EMBER, 12)
                impact(draw, 224, 97, t-beat, 32, EMBER)
            else:
                y = 104 + (index % 2) * 11
                streak(draw, (151, y+4), (218, y), t-beat+0.13, 0.13, IVORY, 4)
                impact(draw, 218, y, t-beat, 16, GOLD)


def panel(slot, name, caption, color, seconds):
    base = Image.new("RGBA", (W, H), "#18232e")
    draw = ImageDraw.Draw(base)
    for row in range(5):
        y = 141 + row * 12
        draw.line((16, y, 304, y), fill="#263542")
    for x in range(-70, 350, 36):
        draw.line((x, 190, x+82, 141), fill="#263542")
    draw.ellipse((139, 147, 174, 159), outline="#536878", width=2)
    draw.line((222, 104, 222, 155), fill="#425665", width=1)
    draw.ellipse((218, 100, 226, 108), outline="#69808d", width=1)
    sharp = Image.new("RGBA", (W, H))
    effects(ImageDraw.Draw(sharp), slot, seconds)
    base.alpha_composite(sharp.filter(ImageFilter.GaussianBlur(5)))
    base.alpha_composite(sharp)
    draw = ImageDraw.Draw(base)
    draw.rounded_rectangle((12, 11, 38, 37), 6, fill=color)
    draw.text((25, 24), slot, fill="#15202a", font=LABEL, anchor="mm")
    draw.text((47, 15), name, fill="#f0f4f8", font=LABEL)
    draw.text((15, 174), caption, fill="#a8bccb", font=SMALL)
    beats = BEATS[slot]
    elapsed = sum(seconds >= beat for beat in beats)
    draw.text((305, 18), f"{elapsed:02}/{len(beats):02}", fill=color, font=SMALL, anchor="ra")
    start, end = 16, 304
    duration = CLIP_END[slot]
    draw.line((start, 201, end, 201), fill="#405260", width=2)
    for beat in beats:
        x = start + (end - start) * beat / duration
        draw.line((x, 197, x, 205), fill=color if seconds >= beat else "#637482", width=2)
    x = start + (end - start) * min(seconds / duration, 1)
    draw.ellipse((x-2, 199, x+2, 203), fill="white")
    return base


def frame(seconds):
    board = Image.new("RGBA", (992, 508), "#101821")
    draw = ImageDraw.Draw(board)
    draw.text((12, 7), "CHAR02  /  SKILL EFFECTS", font=TITLE, fill="#f0f4f8")
    draw.text((13, 38), "Combo timing study   ·   each tick marks a VFX beat", font=SMALL, fill="#a8bccb")
    for i, skill in enumerate(SKILLS):
        board.alpha_composite(panel(*skill, seconds), (12 + 324 * (i % 3), 60 + 224 * (i // 3)))
    return board.convert("RGB")


if __name__ == "__main__":
    frames = [frame(i / FPS) for i in range(round(5.7 * FPS))]
    destination = Path(__file__).with_name("char02_vfx_combo_preview.gif")
    frames[0].save(destination, save_all=True, append_images=frames[1:], duration=42, loop=0, optimize=True)
