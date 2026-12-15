"""Render a subtle seamless MP4 logo loop from the final transparent PNG.
Requires Python, NumPy, and OpenCV (cv2). Run from the project root."""
from pathlib import Path
import math
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/images/satriaplay_mark.png"
DEST = ROOT / "assets/images/satriaplay_logo_animation.mp4"
SIZE, FPS, SECONDS = 720, 30, 5
logo = cv2.imread(str(SOURCE), cv2.IMREAD_UNCHANGED)
if logo is None or logo.shape[2] != 4:
    raise SystemExit("Expected transparent RGBA logo PNG at " + str(SOURCE))
logo = cv2.cvtColor(logo, cv2.COLOR_BGRA2RGBA)

writer = cv2.VideoWriter(str(DEST), cv2.VideoWriter_fourcc(*"mp4v"), FPS, (SIZE, SIZE))
y, x = np.mgrid[0:SIZE, 0:SIZE]
radius = np.sqrt((x - SIZE / 2) ** 2 + (y - SIZE / 2) ** 2)
falloff = np.clip(1.0 - radius / (SIZE * .8), 0, 1)
bg = np.zeros((SIZE, SIZE, 3), dtype=np.uint8)
bg[:] = (24, 14, 7)  # BGR midnight navy
bg[:, :, 0] += (falloff * 13).astype(np.uint8)
bg[:, :, 1] += (falloff * 8).astype(np.uint8)
bg[:, :, 2] += (falloff * 3).astype(np.uint8)

for frame in range(FPS * SECONDS):
    t = frame / (FPS * SECONDS)
    pulse = 0.965 + 0.025 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    width = height = int(650 * pulse)
    mark = cv2.resize(logo, (width, height), interpolation=cv2.INTER_AREA)
    canvas = bg.copy()
    px = (SIZE - width) // 2
    py = (SIZE - height) // 2
    alpha = mark[:, :, 3:4].astype(np.float32) / 255.0
    rgb = mark[:, :, :3][:, :, ::-1].astype(np.float32)  # RGB image to BGR video
    roi = canvas[py:py + height, px:px + width].astype(np.float32)
    # A soft blue halo breathes with the logo; no added dots or unrelated graphics.
    alpha_mask = (alpha[:, :, 0] * 255).astype(np.uint8)
    halo = cv2.GaussianBlur(alpha_mask, (0, 0), 16).astype(np.float32) / 255.0
    halo_level = 0.30 + 0.20 * (0.5 + 0.5 * math.sin(2 * math.pi * t))
    glow = np.zeros_like(roi)
    glow[:] = (255, 115, 30)  # blue in BGR
    roi = np.clip(roi + glow * (halo * halo_level)[:, :, None], 0, 255)
    canvas[py:py + height, px:px + width] = (rgb * alpha + roi * (1 - alpha)).astype(np.uint8)
    writer.write(canvas)
writer.release()
print(f"Wrote {DEST}")

# Separate looping sample of the in-app SatriaLoading whirl ring.
LOADING_DEST = ROOT / "assets/images/satriaplay_loading_preview.mp4"
loading = cv2.VideoWriter(str(LOADING_DEST), cv2.VideoWriter_fourcc(*"mp4v"), FPS, (SIZE, SIZE))
fixed_width = fixed_height = 650
fixed = cv2.resize(logo, (fixed_width, fixed_height), interpolation=cv2.INTER_AREA)
px = (SIZE - fixed_width) // 2
py = (SIZE - fixed_height) // 2
fixed_alpha = fixed[:, :, 3:4].astype(np.float32) / 255.0 * .58
fixed_rgb = fixed[:, :, :3][:, :, ::-1].astype(np.float32)
for frame in range(FPS * 3):
    t = frame / FPS
    canvas = bg.copy()
    roi = canvas[py:py + fixed_height, px:px + fixed_width].astype(np.float32)
    canvas[py:py + fixed_height, px:px + fixed_width] = (fixed_rgb * fixed_alpha + roi * (1 - fixed_alpha)).astype(np.uint8)
    center = (SIZE // 2, SIZE // 2)
    radius = int(SIZE * .305)
    cv2.circle(canvas, center, radius, (115, 52, 18), 3, cv2.LINE_AA)
    # 256-degree rotating arc with a bright leading tip and tapered tail.
    start = -math.pi / 2 + (t / 1.05) * 2 * math.pi
    sweep = math.pi * 1.42
    points = []
    for j in range(54):
        angle = start + sweep * j / 53
        points.append((int(center[0] + radius * math.cos(angle)), int(center[1] + radius * math.sin(angle))))
    for j in range(1, len(points)):
        strength = j / (len(points) - 1)
        color = (int(110 + 90 * strength), int(120 + 110 * strength), 40)  # BGR cyan/blue
        cv2.line(canvas, points[j - 1], points[j], color, 7, cv2.LINE_AA)
    cv2.circle(canvas, points[-1], 9, (245, 250, 255), -1, cv2.LINE_AA)
    loading.write(canvas)
loading.release()
print(f"Wrote {LOADING_DEST}")
