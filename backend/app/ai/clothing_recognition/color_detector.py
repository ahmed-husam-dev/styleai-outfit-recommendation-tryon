"""StyleAI — Clothing Color Detection.

Extracts the dominant color from a clothing image using k-means clustering.
Maps detected RGB values to a comprehensive named color palette with
main colors and their shades/degrees.

No ML training needed — works instantly with high accuracy on real images.
"""

import numpy as np
from PIL import Image
from sklearn.cluster import KMeans

# ──────────────────────────────────────────────────
# COLOR PALETTE — Main colors + degrees/shades
# Each entry: "Display Name" → (R, G, B)
# ──────────────────────────────────────────────────

COLOR_PALETTE = {
    # ── Blacks & Greys ──
    "Black":         (10, 10, 10),
    "Charcoal":      (50, 50, 50),
    "Dark Grey":     (85, 85, 85),
    "Grey":          (130, 130, 130),
    "Light Grey":    (185, 185, 185),

    # ── Whites & Creams ──
    "White":         (250, 250, 250),
    "Off White":     (240, 235, 220),
    "Ivory":         (255, 255, 230),
    "Cream":         (255, 248, 220),

    # ── Browns ──
    "Dark Brown":    (60, 35, 25),
    "Brown":         (110, 70, 50),
    "Light Brown":   (160, 120, 80),
    "Tan":           (210, 180, 140),
    "Camel":         (193, 154, 107),
    "Beige":         (215, 195, 170),
    "Khaki":         (195, 176, 145),

    # ── Blues ──
    "Navy Blue":     (20, 30, 80),
    "Dark Navy":     (40, 45, 75),    # Very dark navy — catches dark navy photos
    "Dark Blue":     (0, 50, 130),
    "Blue":          (30, 100, 200),
    "Royal Blue":    (65, 105, 225),
    "Sky Blue":      (135, 206, 235),
    "Light Blue":    (173, 216, 230),
    "Baby Blue":     (137, 207, 240),
    "Denim Blue":    (70, 100, 150),
    "Dark Denim":    (60, 85, 110),    # Dark blue jeans — sits between Denim Blue and Dark Grey
    "Slate Blue":    (185, 190, 215),  # Light blue-grey — catches pale navy/washed-out blazers
    "Teal":          (0, 128, 128),
    "Turquoise":     (64, 224, 208),

    # ── Reds ──
    "Dark Red":      (139, 0, 0),
    "Red":           (220, 40, 40),
    "Bright Red":    (255, 20, 20),
    "Burgundy":      (128, 0, 32),
    "Maroon":        (128, 0, 0),
    "Wine":          (114, 47, 55),
    "Coral":         (255, 127, 80),
    "Rust":          (183, 65, 14),

    # ── Pinks ──
    "Pink":          (255, 150, 180),
    "Light Pink":    (255, 200, 210),
    "Hot Pink":      (255, 105, 180),
    "Rose":          (188, 74, 96),
    "Blush":         (222, 170, 160),
    "Peach":         (255, 218, 185),
    "Salmon":        (250, 128, 114),

    # ── Oranges ──
    "Orange":        (255, 140, 0),
    "Dark Orange":   (210, 105, 0),
    "Light Orange":  (255, 183, 77),
    "Burnt Orange":  (204, 85, 0),

    # ── Yellows ──
    "Yellow":        (255, 220, 50),
    "Mustard":       (205, 170, 40),
    "Light Yellow":  (255, 255, 180),

    # ── Greens ──
    "Dark Green":    (0, 80, 30),
    "Green":         (56, 142, 60),
    "Light Green":   (144, 238, 144),
    "Olive":         (85, 107, 47),
    "Army Green":    (75, 83, 32),
    "Sage":          (150, 170, 140),
    "Mint":          (152, 255, 200),
    "Forest Green":  (34, 100, 34),

    # ── Purples ──
    "Purple":        (128, 40, 160),
    "Dark Purple":   (75, 0, 110),
    "Lavender":      (180, 150, 210),
    "Lilac":         (200, 162, 200),
    "Mauve":         (153, 102, 137),
    "Plum":          (142, 69, 133),

    # ── Metallics ──
    "Gold":          (212, 175, 55),
    "Rose Gold":     (183, 110, 100),
    "Silver":        (192, 192, 200),
    "Bronze":        (180, 120, 60),
    "Copper":        (184, 115, 51),
}


def _rgb_distance(c1: tuple, c2: tuple) -> float:
    """Weighted Euclidean distance tuned for human color perception.

    Human eyes are most sensitive to green, then red, then blue.
    Uses the low-cost approximation from Color Difference article.
    """
    r_mean = (c1[0] + c2[0]) / 2
    dr = c1[0] - c2[0]
    dg = c1[1] - c2[1]
    db = c1[2] - c2[2]

    # Redmean formula — better perceptual distance than plain Euclidean
    return (
        (2 + r_mean / 256) * dr**2
        + 4 * dg**2
        + (2 + (255 - r_mean) / 256) * db**2
    ) ** 0.5


# Neutral colors — used when RGB channels are very close to each other
_NEUTRAL_COLORS = {
    "Black":      (10, 10, 10),
    "Charcoal":   (50, 50, 50),
    "Dark Grey":  (85, 85, 85),
    "Grey":       (130, 130, 130),
    "Light Grey": (185, 185, 185),
    "Silver":     (192, 192, 200),
    "Off White":  (240, 235, 220),
    "White":      (250, 250, 250),
}


def _closest_color_name(rgb: tuple[int, int, int]) -> str:
    """Find the closest named color for an RGB value."""
    r, g, b = rgb
    spread = max(r, g, b) - min(r, g, b)

    # Check if one channel is clearly dominant (even with low spread)
    # This prevents washed denim blue from being detected as Grey
    max_ch = max(r, g, b)
    has_dominant_channel = False
    if spread >= 8:  # Lowered from 15 — catches desaturated dark blues/navies
        if b == max_ch and (b - r >= 8 or b - g >= 8):
            has_dominant_channel = True  # Blue-ish
        elif r == max_ch and (r - g >= 8 or r - b >= 8):
            has_dominant_channel = True  # Red-ish
        elif g == max_ch and (g - r >= 8 or g - b >= 8):
            has_dominant_channel = True  # Green-ish

    # If channels are very similar AND no dominant channel, it's a neutral
    # This prevents grey shirts from being detected as Sage, Beige, etc.
    if spread < 30 and not has_dominant_channel:
        min_dist = float("inf")
        closest = "Grey"
        for name, palette_rgb in _NEUTRAL_COLORS.items():
            dist = _rgb_distance(rgb, palette_rgb)
            if dist < min_dist:
                min_dist = dist
                closest = name
        return closest

    # Otherwise, search the full palette
    min_dist = float("inf")
    closest = "Black"
    for name, palette_rgb in COLOR_PALETTE.items():
        dist = _rgb_distance(rgb, palette_rgb)
        if dist < min_dist:
            min_dist = dist
            closest = name
    return closest


def _is_background_pixel(r: int, g: int, b: int) -> bool:
    """Check if a pixel is likely background (white, near-white, black, light grey, or transparency pattern)."""
    total = int(r) + int(g) + int(b)
    mn = min(r, g, b)
    mx = max(r, g, b)
    spread = mx - mn

    # Pure white or near-white background
    if total > 650 and mn > 190:
        return True
    # Light grey / off-white studio background
    if mn > 180 and spread < 25:
        return True
    # Pure black or near-black background
    if total < 50:
        return True
    # Checkerboard transparency pattern — two common checker colors
    # Grey checker: ~(191-210, 191-210, 191-210)
    if mn > 185 and spread < 15:
        return True
    # Light checker: ~(230-245, 230-245, 230-245)
    if mn > 225 and spread < 15:
        return True
    return False




def _handle_transparency(image: Image.Image) -> Image.Image:
    """Convert RGBA images to RGB with white background, handle transparency properly."""
    if image.mode == "RGBA":
        # Create white background and paste using alpha mask
        white_bg = Image.new("RGB", image.size, (255, 255, 255))
        white_bg.paste(image, mask=image.split()[3])
        return white_bg
    return image.convert("RGB")


def detect_color(image: Image.Image, n_clusters: int = 5) -> tuple[str, tuple[int, int, int]]:
    """Detect the dominant color of a clothing item.

    Args:
        image: PIL Image (preferably with background removed).
        n_clusters: Number of color clusters for k-means.

    Returns:
        (color_name, dominant_rgb)
    """
    # Handle transparency properly
    image = _handle_transparency(image)

    # Resize for faster processing
    small = image.resize((150, 150), Image.LANCZOS)
    arr = np.array(small)

    # Focus on the CENTER of the image (less background contamination)
    h, w = arr.shape[:2]
    margin_y, margin_x = h // 5, w // 5
    center_crop = arr[margin_y:h - margin_y, margin_x:w - margin_x]
    pixels = center_crop.reshape(-1, 3)

    # Filter out background pixels
    mask = np.array([
        not _is_background_pixel(p[0], p[1], p[2]) for p in pixels
    ])
    foreground = pixels[mask]

    # If foreground is small relative to very-bright pixels, the item is likely white/light.
    # White clothing has the same color as studio backgrounds — most pixels get filtered.
    # Condition: < 35% foreground AND > 62% very bright (> 215 in all channels).
    # Guard: if the foreground pixels are very dark (avg brightness < 100), the item is
    # a dark-colored item (e.g. black belt) on a white background — don't return white.
    if len(foreground) < int(len(pixels) * 0.35):
        very_bright_mask = (pixels[:, 0] > 215) & (pixels[:, 1] > 215) & (pixels[:, 2] > 215)
        if very_bright_mask.sum() / len(pixels) > 0.62:
            if len(foreground) > 0:
                fg_brightness = foreground.mean()
                if fg_brightness < 100:
                    pass  # Dark item on white background — skip white detection
                else:
                    light_pixels = pixels[very_bright_mask]
                    avg_rgb = tuple(light_pixels.mean(axis=0).astype(int))
                    return _closest_color_name(avg_rgb), avg_rgb
            else:
                light_pixels = pixels[very_bright_mask]
                avg_rgb = tuple(light_pixels.mean(axis=0).astype(int))
                return _closest_color_name(avg_rgb), avg_rgb

    if len(foreground) < 100:
        # Fall back to full image with filtering
        pixels = arr.reshape(-1, 3)
        mask = np.array([
            not _is_background_pixel(p[0], p[1], p[2]) for p in pixels
        ])
        foreground = pixels[mask]
        # Re-check on full image
        if len(foreground) < int(len(pixels) * 0.35):
            very_bright_mask = (pixels[:, 0] > 215) & (pixels[:, 1] > 215) & (pixels[:, 2] > 215)
            if very_bright_mask.sum() / len(pixels) > 0.62:
                light_pixels = pixels[very_bright_mask]
                avg_rgb = tuple(light_pixels.mean(axis=0).astype(int))
                return _closest_color_name(avg_rgb), avg_rgb

    if len(foreground) < 50:
        foreground = pixels

    # K-means clustering
    unique_colors = len(np.unique(foreground, axis=0))
    actual_clusters = min(n_clusters, max(1, unique_colors))

    kmeans = KMeans(n_clusters=actual_clusters, n_init=10, random_state=42)
    kmeans.fit(foreground)

    # Sort clusters by size (largest first)
    labels, counts = np.unique(kmeans.labels_, return_counts=True)
    sorted_indices = np.argsort(-counts)

    # Pick the dominant cluster that isn't a background color
    for idx in sorted_indices:
        cluster_idx = labels[idx]
        rgb = tuple(kmeans.cluster_centers_[cluster_idx].astype(int))

        if _is_background_pixel(rgb[0], rgb[1], rgb[2]):
            continue

        color_name = _closest_color_name(rgb)
        return color_name, rgb

    # Fallback
    dominant_idx = labels[sorted_indices[0]]
    dominant_rgb = tuple(kmeans.cluster_centers_[dominant_idx].astype(int))
    return _closest_color_name(dominant_rgb), dominant_rgb
