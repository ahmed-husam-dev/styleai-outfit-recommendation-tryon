"""StyleAI — Fashion Outfit Dataset Generator.

Generates training data for the compatibility model using real-world
fashion knowledge and 2024-2025 trends.

Each sample is a pair of items with a compatibility label:
  - 1.0 = Great match (items frequently worn together)
  - 0.5 = Acceptable match
  - 0.0 = Bad match (clashing)

The dataset encodes:
  - Classic fashion rules (black goes with everything, etc.)
  - 2024-2025 trends (earth tones, monochrome, quiet luxury, etc.)
  - Real outfit formulas people actually wear
  - Complete outfits with accessories (watches, bags, belts, etc.)
  - Anti-patterns (sporty+formal clash, pattern overload, etc.)
"""

from __future__ import annotations
import random
import numpy as np


# ──────────────────────────────────────────────────
# Item Attribute Encoding
# ──────────────────────────────────────────────────

CATEGORIES = ["Tops", "Bottoms", "Dresses", "Shoes", "Jackets",
              "Watch", "Bag", "Belt", "Necklace", "Ring",
              "Sunglasses", "Hat", "Bracelet", "Scarf"]
COLORS = [
    "Black", "Charcoal", "Dark Grey", "Grey", "Light Grey",
    "White", "Off White", "Ivory", "Cream",
    "Dark Brown", "Brown", "Light Brown", "Tan", "Camel", "Beige", "Khaki",
    "Navy Blue", "Dark Blue", "Blue", "Royal Blue", "Sky Blue", "Light Blue",
    "Denim Blue", "Teal",
    "Dark Red", "Red", "Burgundy", "Maroon", "Wine", "Coral", "Rust",
    "Pink", "Light Pink", "Hot Pink", "Rose", "Blush", "Peach", "Salmon",
    "Orange", "Dark Orange", "Burnt Orange",
    "Yellow", "Gold", "Mustard",
    "Dark Green", "Green", "Light Green", "Olive", "Army Green", "Sage",
    "Forest Green",
    "Purple", "Dark Purple", "Lavender", "Lilac", "Mauve", "Plum",
    "Silver", "Rose Gold", "Bronze", "Copper",
]
STYLES = ["Casual", "Formal", "Sporty"]
TEXTURES = ["Plain", "Horizontal Stripes", "Vertical Stripes", "Plaid",
            "Patterned", "Textured"]

# One-hot dimensions
CAT_DIM = len(CATEGORIES)
COLOR_DIM = len(COLORS)
STYLE_DIM = len(STYLES)
TEXTURE_DIM = len(TEXTURES)
ITEM_DIM = CAT_DIM + COLOR_DIM + STYLE_DIM + TEXTURE_DIM


def encode_item(item: dict) -> np.ndarray:
    """Encode a wardrobe item as a feature vector.

    One-hot encodes: category/subcategory + color + style + texture.
    Returns numpy array of shape (ITEM_DIM,).
    """
    vec = np.zeros(ITEM_DIM, dtype=np.float32)

    # Use subcategory for accessories, category for main items
    cat = item.get("subcategory", "") or item.get("category", "")
    if cat == "Accessories":
        cat = item.get("subcategory", "Accessories")
    if cat in CATEGORIES:
        vec[CATEGORIES.index(cat)] = 1.0

    color = item.get("color", "")
    if color in COLORS:
        vec[CAT_DIM + COLORS.index(color)] = 1.0

    style = item.get("style", "")
    if style in STYLES:
        vec[CAT_DIM + COLOR_DIM + STYLES.index(style)] = 1.0

    texture = item.get("texture", "")
    if texture in TEXTURES:
        vec[CAT_DIM + COLOR_DIM + STYLE_DIM + TEXTURES.index(texture)] = 1.0

    return vec


# ──────────────────────────────────────────────────
# Real Outfit Templates — What People Actually Wear
# ──────────────────────────────────────────────────

# Each template: list of (category, colors[], style, textures[])
# These represent real COMPLETE outfits people commonly wear

OUTFIT_TEMPLATES = [
    # ═══════════════════════════════════════════════
    # CASUAL EVERYDAY — COMPLETE OUTFITS
    # ═══════════════════════════════════════════════

    # White tee + blue jeans + white sneakers + silver watch + black belt
    [("Tops", ["White", "Off White"], "Casual", ["Plain"]),
     ("Bottoms", ["Denim Blue", "Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Off White"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"]),
     ("Belt", ["Brown", "Black"], "Casual", ["Plain"])],

    # Black tee + black jeans + black shoes + black watch (all black)
    [("Tops", ["Black", "Charcoal"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Charcoal"], "Casual", ["Plain"]),
     ("Shoes", ["Black"], "Casual", ["Plain"]),
     ("Watch", ["Black"], "Casual", ["Plain"]),
     ("Belt", ["Black"], "Casual", ["Plain"]),
     ("Sunglasses", ["Black"], "Casual", ["Plain"])],

    # Grey hoodie + jeans + sneakers + casual bag
    [("Tops", ["Grey", "Light Grey", "Dark Grey"], "Casual", ["Plain"]),
     ("Bottoms", ["Denim Blue", "Blue"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Grey"], "Casual", ["Plain"]),
     ("Bag", ["Black", "Grey", "Navy Blue"], "Casual", ["Plain"])],

    # Navy polo + khaki chinos + brown shoes + brown belt + silver watch
    [("Tops", ["Navy Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Bottoms", ["Khaki", "Tan", "Beige"], "Casual", ["Plain"]),
     ("Shoes", ["Brown", "Dark Brown", "Tan"], "Casual", ["Plain"]),
     ("Belt", ["Brown", "Tan"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Gold"], "Casual", ["Plain"])],

    # Striped shirt + jeans + sneakers + minimal accessories
    [("Tops", ["Blue", "Navy Blue", "White"], "Casual", ["Horizontal Stripes", "Vertical Stripes"]),
     ("Bottoms", ["Denim Blue", "Dark Blue", "Black"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"])],

    # Olive tee + beige pants + white shoes + canvas bag
    [("Tops", ["Olive", "Army Green", "Sage", "Khaki"], "Casual", ["Plain"]),
     ("Bottoms", ["Beige", "Cream", "Khaki", "Tan"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Off White"], "Casual", ["Plain"]),
     ("Bag", ["Beige", "Tan", "Khaki"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # 2024-2025 TRENDING: EARTH TONES — COMPLETE
    # ═══════════════════════════════════════════════

    # Brown/camel top + beige bottom + brown shoes + gold watch + leather belt
    [("Tops", ["Brown", "Camel", "Tan", "Light Brown"], "Casual", ["Plain"]),
     ("Bottoms", ["Beige", "Cream", "Khaki", "Off White"], "Casual", ["Plain"]),
     ("Shoes", ["Brown", "Camel", "Tan"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Bronze", "Brown"], "Casual", ["Plain"]),
     ("Belt", ["Brown", "Tan", "Camel"], "Casual", ["Plain"]),
     ("Bag", ["Brown", "Tan", "Beige"], "Casual", ["Plain"])],

    # Rust top + dark bottoms + accessories
    [("Tops", ["Rust", "Burnt Orange", "Dark Orange"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Dark Brown", "Navy Blue"], "Casual", ["Plain"]),
     ("Shoes", ["Black", "Brown", "Dark Brown"], "Casual", ["Plain"]),
     ("Watch", ["Black", "Bronze"], "Casual", ["Plain"]),
     ("Belt", ["Black", "Dark Brown"], "Casual", ["Plain"])],

    # Sage green + cream + white (nature palette)
    [("Tops", ["Sage", "Light Green", "Olive"], "Casual", ["Plain"]),
     ("Bottoms", ["Cream", "Beige", "Off White"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Beige"], "Casual", ["Plain"]),
     ("Bag", ["Beige", "Cream", "White"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Silver"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # 2024-2025 TRENDING: QUIET LUXURY — COMPLETE
    # ═══════════════════════════════════════════════

    # Cream knit + camel trousers + brown loafers + gold watch + leather bag
    [("Tops", ["Cream", "Off White", "Ivory"], "Casual", ["Textured", "Plain"]),
     ("Bottoms", ["Camel", "Tan", "Beige"], "Casual", ["Plain"]),
     ("Shoes", ["Brown", "Camel", "Dark Brown"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Rose Gold"], "Casual", ["Plain"]),
     ("Belt", ["Brown", "Camel"], "Casual", ["Plain"]),
     ("Bag", ["Brown", "Camel", "Tan"], "Casual", ["Plain"]),
     ("Sunglasses", ["Brown", "Black"], "Casual", ["Plain"])],

    # Light grey cashmere + navy trousers + black shoes + silver accessories
    [("Tops", ["Light Grey", "Grey"], "Casual", ["Textured", "Plain"]),
     ("Bottoms", ["Navy Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Shoes", ["Black", "Dark Brown"], "Casual", ["Plain"]),
     ("Watch", ["Silver"], "Casual", ["Plain"]),
     ("Belt", ["Black"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # 2024-2025 TRENDING: MONOCHROME — COMPLETE
    # ═══════════════════════════════════════════════

    # All navy + silver watch
    [("Tops", ["Navy Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Bottoms", ["Navy Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Shoes", ["Navy Blue", "Dark Blue", "Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"]),
     ("Bag", ["Navy Blue", "Black"], "Casual", ["Plain"])],

    # All grey + silver
    [("Tops", ["Grey", "Light Grey"], "Casual", ["Plain"]),
     ("Bottoms", ["Grey", "Dark Grey", "Charcoal"], "Casual", ["Plain"]),
     ("Shoes", ["Grey", "White", "Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver"], "Casual", ["Plain"]),
     ("Sunglasses", ["Grey", "Silver"], "Casual", ["Plain"])],

    # All white/cream
    [("Tops", ["White", "Off White", "Cream"], "Casual", ["Plain"]),
     ("Bottoms", ["White", "Off White", "Cream", "Beige"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Off White", "Beige"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Rose Gold"], "Casual", ["Plain"]),
     ("Bag", ["White", "Cream", "Beige"], "Casual", ["Plain"])],

    # All brown/tan
    [("Tops", ["Brown", "Light Brown", "Camel"], "Casual", ["Plain"]),
     ("Bottoms", ["Tan", "Beige", "Khaki"], "Casual", ["Plain"]),
     ("Shoes", ["Brown", "Camel", "Tan"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Bronze"], "Casual", ["Plain"]),
     ("Belt", ["Brown", "Tan"], "Casual", ["Plain"])],

    # All black complete outfit
    [("Tops", ["Black"], "Casual", ["Plain"]),
     ("Bottoms", ["Black"], "Casual", ["Plain"]),
     ("Shoes", ["Black"], "Casual", ["Plain"]),
     ("Jackets", ["Black"], "Casual", ["Plain"]),
     ("Watch", ["Black"], "Casual", ["Plain"]),
     ("Belt", ["Black"], "Casual", ["Plain"]),
     ("Bag", ["Black"], "Casual", ["Plain"]),
     ("Sunglasses", ["Black"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # 2024-2025 TRENDING: BOLD ACCENT — COMPLETE
    # ═══════════════════════════════════════════════

    # Red top + black everything + silver watch
    [("Tops", ["Red", "Dark Red", "Burgundy"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Charcoal"], "Casual", ["Plain"]),
     ("Shoes", ["Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"]),
     ("Belt", ["Black"], "Casual", ["Plain"])],

    # Mustard accent + neutrals
    [("Tops", ["Mustard", "Yellow", "Gold"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Navy Blue", "Dark Blue"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Black", "Brown"], "Casual", ["Plain"]),
     ("Watch", ["Gold"], "Casual", ["Plain"])],

    # Purple accent + neutrals + silver
    [("Tops", ["Purple", "Lavender", "Lilac"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "White", "Grey"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver"], "Casual", ["Plain"]),
     ("Bag", ["Black", "White"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # FORMAL / BUSINESS — COMPLETE WITH ACCESSORIES
    # ═══════════════════════════════════════════════

    # White shirt + black trousers + black shoes + silver watch + black belt
    [("Tops", ["White"], "Formal", ["Plain"]),
     ("Bottoms", ["Black", "Charcoal"], "Formal", ["Plain"]),
     ("Shoes", ["Black"], "Formal", ["Plain"]),
     ("Watch", ["Silver", "Gold"], "Formal", ["Plain"]),
     ("Belt", ["Black"], "Formal", ["Plain"])],

    # Light blue shirt + navy trousers + brown shoes + brown belt + gold watch
    [("Tops", ["Light Blue", "Sky Blue", "Baby Blue"], "Formal", ["Plain"]),
     ("Bottoms", ["Navy Blue", "Dark Blue"], "Formal", ["Plain"]),
     ("Shoes", ["Brown", "Dark Brown"], "Formal", ["Plain"]),
     ("Belt", ["Brown", "Dark Brown"], "Formal", ["Plain"]),
     ("Watch", ["Gold", "Silver"], "Formal", ["Plain"])],

    # Pink shirt + grey trousers + formal accessories
    [("Tops", ["Pink", "Light Pink", "Blush"], "Formal", ["Plain"]),
     ("Bottoms", ["Grey", "Light Grey", "Charcoal"], "Formal", ["Plain"]),
     ("Shoes", ["Black", "Brown"], "Formal", ["Plain"]),
     ("Watch", ["Silver", "Rose Gold"], "Formal", ["Plain"]),
     ("Belt", ["Black", "Brown"], "Formal", ["Plain"])],

    # Charcoal suit + full accessories
    [("Tops", ["White", "Light Blue"], "Formal", ["Plain"]),
     ("Bottoms", ["Charcoal", "Dark Grey"], "Formal", ["Plain"]),
     ("Shoes", ["Black"], "Formal", ["Plain"]),
     ("Jackets", ["Charcoal", "Dark Grey"], "Formal", ["Plain"]),
     ("Watch", ["Silver"], "Formal", ["Plain"]),
     ("Belt", ["Black"], "Formal", ["Plain"])],

    # Navy suit + brown accessories
    [("Tops", ["White", "Light Blue"], "Formal", ["Plain"]),
     ("Bottoms", ["Navy Blue", "Dark Blue"], "Formal", ["Plain"]),
     ("Shoes", ["Brown", "Dark Brown", "Black"], "Formal", ["Plain"]),
     ("Jackets", ["Navy Blue", "Dark Blue"], "Formal", ["Plain"]),
     ("Watch", ["Gold", "Silver"], "Formal", ["Plain"]),
     ("Belt", ["Brown", "Dark Brown"], "Formal", ["Plain"])],

    # Formal with necklace (women's)
    [("Tops", ["White", "Black", "Cream"], "Formal", ["Plain"]),
     ("Bottoms", ["Black", "Navy Blue"], "Formal", ["Plain"]),
     ("Shoes", ["Black", "Beige"], "Formal", ["Plain"]),
     ("Necklace", ["Gold", "Silver", "Rose Gold"], "Formal", ["Plain"]),
     ("Watch", ["Gold", "Silver"], "Formal", ["Plain"])],

    # ═══════════════════════════════════════════════
    # SPORTY / ATHLETIC — COMPLETE
    # ═══════════════════════════════════════════════

    # Black sporty complete
    [("Tops", ["Black", "Charcoal"], "Sporty", ["Plain"]),
     ("Bottoms", ["Black", "Charcoal", "Dark Grey"], "Sporty", ["Plain"]),
     ("Shoes", ["Black", "White"], "Sporty", ["Plain"]),
     ("Watch", ["Black"], "Sporty", ["Plain"]),
     ("Bag", ["Black"], "Sporty", ["Plain"]),
     ("Hat", ["Black"], "Sporty", ["Plain"])],

    # White sporty + navy
    [("Tops", ["White"], "Sporty", ["Plain"]),
     ("Bottoms", ["Navy Blue", "Black"], "Sporty", ["Plain"]),
     ("Shoes", ["White", "Black"], "Sporty", ["Plain"]),
     ("Watch", ["White", "Black"], "Sporty", ["Plain"]),
     ("Hat", ["White", "Navy Blue"], "Sporty", ["Plain"])],

    # Bold sporty — red/orange
    [("Tops", ["Red", "Orange", "Coral"], "Sporty", ["Plain", "Patterned"]),
     ("Bottoms", ["Black", "Navy Blue"], "Sporty", ["Plain"]),
     ("Shoes", ["Black", "White", "Red"], "Sporty", ["Plain"]),
     ("Watch", ["Black", "Red"], "Sporty", ["Plain"]),
     ("Sunglasses", ["Black"], "Sporty", ["Plain"])],

    # ═══════════════════════════════════════════════
    # WITH JACKETS — COMPLETE
    # ═══════════════════════════════════════════════

    # Leather jacket outfit + accessories
    [("Tops", ["White", "Black"], "Casual", ["Plain"]),
     ("Bottoms", ["Denim Blue", "Blue", "Black"], "Casual", ["Plain"]),
     ("Shoes", ["Black", "White"], "Casual", ["Plain"]),
     ("Jackets", ["Black", "Dark Brown"], "Casual", ["Plain"]),
     ("Watch", ["Black", "Silver"], "Casual", ["Plain"]),
     ("Belt", ["Black"], "Casual", ["Plain"]),
     ("Sunglasses", ["Black"], "Casual", ["Plain"])],

    # Camel coat + dark outfit (trending 2024-2025)
    [("Tops", ["Black", "White", "Dark Grey"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Charcoal", "Dark Blue"], "Casual", ["Plain"]),
     ("Shoes", ["Black", "White"], "Casual", ["Plain"]),
     ("Jackets", ["Camel", "Tan", "Beige", "Light Brown"], "Casual", ["Plain"]),
     ("Watch", ["Gold"], "Casual", ["Plain"]),
     ("Bag", ["Black", "Camel"], "Casual", ["Plain"]),
     ("Scarf", ["Beige", "Camel", "Grey"], "Casual", ["Plain"])],

    # Denim jacket combo
    [("Tops", ["Grey", "Black", "White", "Navy Blue"], "Casual", ["Plain"]),
     ("Bottoms", ["Black", "Khaki"], "Casual", ["Plain"]),
     ("Shoes", ["White", "Black"], "Casual", ["Plain"]),
     ("Jackets", ["Denim Blue", "Blue"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # DRESS OUTFITS — COMPLETE WITH ACCESSORIES
    # ═══════════════════════════════════════════════

    # Little black dress + heels + gold accessories
    [("Dresses", ["Black"], "Formal", ["Plain"]),
     ("Shoes", ["Black", "Red", "Gold"], "Formal", ["Plain"]),
     ("Necklace", ["Gold", "Silver"], "Formal", ["Plain"]),
     ("Bracelet", ["Gold", "Silver"], "Formal", ["Plain"]),
     ("Bag", ["Black", "Gold"], "Formal", ["Plain"])],

    # Red dress + black shoes + minimal gold
    [("Dresses", ["Red", "Dark Red", "Wine", "Burgundy"], "Formal", ["Plain"]),
     ("Shoes", ["Black", "Gold"], "Formal", ["Plain"]),
     ("Necklace", ["Gold"], "Formal", ["Plain"]),
     ("Bag", ["Black"], "Formal", ["Plain"])],

    # Casual summer dress + sandals + straw bag
    [("Dresses", ["White", "Light Blue", "Pink", "Peach", "Sage"], "Casual", ["Plain", "Patterned"]),
     ("Shoes", ["White", "Beige", "Tan", "Brown"], "Casual", ["Plain"]),
     ("Bag", ["Beige", "Tan", "Brown"], "Casual", ["Plain"]),
     ("Sunglasses", ["Brown", "Black"], "Casual", ["Plain"]),
     ("Hat", ["Beige", "White", "Cream"], "Casual", ["Plain"])],

    # Navy dress + nude shoes + gold accessories
    [("Dresses", ["Navy Blue", "Dark Blue"], "Formal", ["Plain"]),
     ("Shoes", ["Beige", "Tan", "Camel", "Gold"], "Formal", ["Plain"]),
     ("Necklace", ["Gold", "Rose Gold"], "Formal", ["Plain"]),
     ("Watch", ["Gold"], "Formal", ["Plain"]),
     ("Bag", ["Beige", "Gold", "Navy Blue"], "Formal", ["Plain"])],

    # Floral dress + neutral accessories
    [("Dresses", ["Blue", "Pink", "Green", "Lavender"], "Casual", ["Patterned"]),
     ("Shoes", ["White", "Beige", "Black"], "Casual", ["Plain"]),
     ("Bag", ["White", "Beige", "Black"], "Casual", ["Plain"]),
     ("Sunglasses", ["Black", "Brown"], "Casual", ["Plain"])],

    # ═══════════════════════════════════════════════
    # ACCESSORY-FOCUSED RULES
    # Metal matching: watch + belt buckle + rings should match
    # ═══════════════════════════════════════════════

    # Gold metals together
    [("Watch", ["Gold"], "Casual", ["Plain"]),
     ("Necklace", ["Gold"], "Casual", ["Plain"]),
     ("Bracelet", ["Gold"], "Casual", ["Plain"]),
     ("Ring", ["Gold"], "Casual", ["Plain"])],

    # Silver metals together
    [("Watch", ["Silver"], "Casual", ["Plain"]),
     ("Necklace", ["Silver"], "Casual", ["Plain"]),
     ("Bracelet", ["Silver"], "Casual", ["Plain"]),
     ("Ring", ["Silver"], "Casual", ["Plain"])],

    # Rose gold set
    [("Watch", ["Rose Gold"], "Casual", ["Plain"]),
     ("Necklace", ["Rose Gold"], "Casual", ["Plain"]),
     ("Bracelet", ["Rose Gold"], "Casual", ["Plain"])],

    # Brown leather accessories match
    [("Belt", ["Brown", "Dark Brown"], "Casual", ["Plain"]),
     ("Shoes", ["Brown", "Dark Brown"], "Casual", ["Plain"]),
     ("Bag", ["Brown", "Dark Brown", "Tan"], "Casual", ["Plain"]),
     ("Watch", ["Gold", "Bronze"], "Casual", ["Plain"])],

    # Black leather accessories match
    [("Belt", ["Black"], "Casual", ["Plain"]),
     ("Shoes", ["Black"], "Casual", ["Plain"]),
     ("Bag", ["Black"], "Casual", ["Plain"]),
     ("Watch", ["Silver", "Black"], "Casual", ["Plain"])],
]

# ── BAD COMBINATIONS (negative examples) ──
BAD_COMBOS = [
    # Sporty + Formal clash
    [("Tops", ["Red", "Blue"], "Sporty", ["Plain"]),
     ("Bottoms", ["Black", "Navy Blue"], "Formal", ["Plain"]),
     ("Shoes", ["Black"], "Formal", ["Plain"]),
     ("Watch", ["Gold"], "Formal", ["Plain"])],

    # Formal top + sporty shoes
    [("Tops", ["White", "Light Blue"], "Formal", ["Plain"]),
     ("Bottoms", ["Black"], "Formal", ["Plain"]),
     ("Shoes", ["Red", "Orange", "White"], "Sporty", ["Plain"])],

    # Too many patterns
    [("Tops", ["Blue", "Red"], "Casual", ["Horizontal Stripes"]),
     ("Bottoms", ["Brown", "Green"], "Casual", ["Plaid"]),
     ("Shoes", ["White"], "Casual", ["Patterned"]),
     ("Scarf", ["Red", "Blue"], "Casual", ["Patterned"])],

    # Clashing bright colors
    [("Tops", ["Red", "Hot Pink", "Orange"], "Casual", ["Plain"]),
     ("Bottoms", ["Purple", "Yellow"], "Casual", ["Plain"]),
     ("Shoes", ["Orange", "Red"], "Casual", ["Plain"]),
     ("Bag", ["Green", "Yellow"], "Casual", ["Plain"])],

    # Mixed metals — gold watch + silver necklace
    [("Watch", ["Gold"], "Casual", ["Plain"]),
     ("Necklace", ["Silver"], "Casual", ["Plain"]),
     ("Bracelet", ["Gold"], "Casual", ["Plain"])],

    # Brown shoes + black belt (classic mismatch)
    [("Shoes", ["Brown", "Tan"], "Formal", ["Plain"]),
     ("Belt", ["Black"], "Formal", ["Plain"])],

    # Sporty hat with formal outfit
    [("Tops", ["White"], "Formal", ["Plain"]),
     ("Bottoms", ["Black"], "Formal", ["Plain"]),
     ("Shoes", ["Black"], "Formal", ["Plain"]),
     ("Hat", ["Red", "Blue"], "Sporty", ["Plain"])],
]


def _make_item(template_entry: tuple) -> dict:
    """Create a random item from a template entry."""
    category, colors, style, textures = template_entry
    return {
        "category": category,
        "subcategory": category if category not in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets") else "",
        "color": random.choice(colors),
        "style": style,
        "texture": random.choice(textures),
    }


def generate_dataset(n_positive: int = 10000, n_negative: int = 5000) -> list[tuple]:
    """Generate training dataset of item pairs with compatibility labels.

    Returns:
        List of (item_a_vec, item_b_vec, label) where label is 0.0 or 1.0
    """
    dataset = []

    # ── Positive samples from templates ──
    per_template = max(1, n_positive // len(OUTFIT_TEMPLATES))
    for template in OUTFIT_TEMPLATES:
        for _ in range(per_template):
            items = [_make_item(entry) for entry in template]
            # Create all pairwise positive examples within this outfit
            for i in range(len(items)):
                for j in range(i + 1, len(items)):
                    vec_a = encode_item(items[i])
                    vec_b = encode_item(items[j])
                    dataset.append((vec_a, vec_b, 1.0))

    # ── Negative samples from bad combos ──
    per_bad = max(1, (n_negative // 2) // max(1, len(BAD_COMBOS)))
    for template in BAD_COMBOS:
        for _ in range(per_bad):
            items = [_make_item(entry) for entry in template]
            for i in range(len(items)):
                for j in range(i + 1, len(items)):
                    vec_a = encode_item(items[i])
                    vec_b = encode_item(items[j])
                    dataset.append((vec_a, vec_b, 0.0))

    # ── Random negative samples (random item pairings) ──
    remaining = n_negative - len([d for d in dataset if d[2] == 0.0])
    for _ in range(max(0, remaining)):
        item_a = {
            "category": random.choice(CATEGORIES),
            "color": random.choice(COLORS),
            "style": random.choice(STYLES),
            "texture": random.choice(TEXTURES),
        }
        item_b = {
            "category": random.choice(CATEGORIES),
            "color": random.choice(COLORS),
            "style": random.choice(STYLES),
            "texture": random.choice(TEXTURES),
        }
        vec_a = encode_item(item_a)
        vec_b = encode_item(item_b)
        dataset.append((vec_a, vec_b, 0.3))

    random.shuffle(dataset)
    return dataset
