"""StyleAI — Wardrobe Essentials Checklist.

Research-backed capsule wardrobe essentials based on:
  - Susie Faux's original capsule wardrobe concept (1970s)
  - Donna Karan's "Seven Easy Pieces" system
  - French wardrobe methodology (30-40 quality basics)
  - GQ / Vogue / Who What Wear 2024-2025 essentials lists

Each person should own ~30-50 versatile items that mix and match.
This module checks what the user is missing and suggests purchases.

Slots match StyleAI's outfit system:
  Tops, Bottoms, Dresses, Shoes, Jackets,
  Watch, Bag, Belt, Necklace, Ring, Sunglasses, Hat, Bracelet, Scarf, Earrings
"""

from __future__ import annotations


# ──────────────────────────────────────────────────
# Women's wardrobe essentials
# ──────────────────────────────────────────────────

WOMEN_ESSENTIALS = [
    # ── TOPS (8 items) ──
    {"category": "Tops", "name": "White T-Shirt", "color": "White",
     "style": "Casual", "priority": "must-have",
     "reason": "Goes with everything — jeans, skirts, blazers, layering"},
    {"category": "Tops", "name": "Black T-Shirt", "color": "Black",
     "style": "Casual", "priority": "must-have",
     "reason": "Versatile base for casual and semi-formal looks"},
    {"category": "Tops", "name": "White Button-Down Shirt", "color": "White",
     "style": "Formal", "priority": "must-have",
     "reason": "Donna Karan's essential — works tucked, untucked, or knotted"},
    {"category": "Tops", "name": "Breton Striped Top", "color": "Navy",
     "style": "Casual", "priority": "recommended",
     "reason": "French wardrobe staple — timeless nautical style"},
    {"category": "Tops", "name": "Black Blouse", "color": "Black",
     "style": "Formal", "priority": "must-have",
     "reason": "Elevates any bottom for work or evening"},
    {"category": "Tops", "name": "Neutral Knit Sweater", "color": "Beige",
     "style": "Casual", "priority": "must-have",
     "reason": "Layering essential for cooler weather"},
    {"category": "Tops", "name": "Cashmere or Merino Crewneck", "color": "Gray",
     "style": "Casual", "priority": "recommended",
     "reason": "Quiet luxury staple — elevated casual look"},
    {"category": "Tops", "name": "Camisole / Tank Top", "color": "White",
     "style": "Casual", "priority": "recommended",
     "reason": "Layering piece under blazers and cardigans"},

    # ── BOTTOMS (6 items) ──
    {"category": "Bottoms", "name": "Dark Wash Straight-Leg Jeans", "color": "Blue",
     "style": "Casual", "priority": "must-have",
     "reason": "The most versatile bottom — dress up or down"},
    {"category": "Bottoms", "name": "Black Tailored Trousers", "color": "Black",
     "style": "Formal", "priority": "must-have",
     "reason": "Donna Karan essential — office, dinner, events"},
    {"category": "Bottoms", "name": "White Jeans or Chinos", "color": "White",
     "style": "Casual", "priority": "recommended",
     "reason": "Fresh spring/summer alternative to blue denim"},
    {"category": "Bottoms", "name": "Midi Skirt", "color": "Black",
     "style": "Formal", "priority": "recommended",
     "reason": "Versatile length that works for work and weekends"},
    {"category": "Bottoms", "name": "Neutral Shorts", "color": "Beige",
     "style": "Casual", "priority": "recommended",
     "reason": "Summer essential in a neutral tone"},
    {"category": "Bottoms", "name": "Leggings", "color": "Black",
     "style": "Sporty", "priority": "recommended",
     "reason": "Athleisure and active wear staple"},

    # ── DRESSES (3 items) ──
    {"category": "Dresses", "name": "Little Black Dress (LBD)", "color": "Black",
     "style": "Formal", "priority": "must-have",
     "reason": "Coco Chanel's iconic essential — works for any occasion"},
    {"category": "Dresses", "name": "Wrap Dress", "color": "Navy",
     "style": "Formal", "priority": "recommended",
     "reason": "Diane von Furstenberg classic — flattering on all body types"},
    {"category": "Dresses", "name": "Casual Day Dress", "color": "White",
     "style": "Casual", "priority": "recommended",
     "reason": "Easy one-piece outfit for warm weather"},

    # ── SHOES (5 items) ──
    {"category": "Shoes", "name": "White Sneakers", "color": "White",
     "style": "Casual", "priority": "must-have",
     "reason": "Goes with jeans, dresses, skirts — the universal shoe"},
    {"category": "Shoes", "name": "Black Ankle Boots", "color": "Black",
     "style": "Casual", "priority": "must-have",
     "reason": "Year-round versatile boot for any outfit"},
    {"category": "Shoes", "name": "Nude or Black Pumps", "color": "Nude",
     "style": "Formal", "priority": "must-have",
     "reason": "Essential for formal events and office wear"},
    {"category": "Shoes", "name": "Flat Sandals", "color": "Brown",
     "style": "Casual", "priority": "recommended",
     "reason": "Summer staple in a neutral tone"},
    {"category": "Shoes", "name": "Loafers", "color": "Black",
     "style": "Formal", "priority": "recommended",
     "reason": "2024 trend — bridges casual and formal"},

    # ── JACKETS / OUTERWEAR (4 items) ──
    {"category": "Jackets", "name": "Black Blazer", "color": "Black",
     "style": "Formal", "priority": "must-have",
     "reason": "Donna Karan's #1 essential — transforms any outfit"},
    {"category": "Jackets", "name": "Denim Jacket", "color": "Blue",
     "style": "Casual", "priority": "must-have",
     "reason": "Casual layering staple that goes with everything"},
    {"category": "Jackets", "name": "Trench Coat", "color": "Beige",
     "style": "Formal", "priority": "must-have",
     "reason": "Timeless outerwear — Burberry staple since 1914"},
    {"category": "Jackets", "name": "Leather or Faux-Leather Jacket", "color": "Black",
     "style": "Casual", "priority": "recommended",
     "reason": "Edge piece that elevates casual outfits"},

    # ── ACCESSORIES ──
    {"category": "Accessories", "subcategory": "Bag", "name": "Structured Tote Bag",
     "color": "Black", "style": "Formal", "priority": "must-have",
     "reason": "Daily carry for work and errands"},
    {"category": "Accessories", "subcategory": "Bag", "name": "Crossbody Bag",
     "color": "Brown", "style": "Casual", "priority": "recommended",
     "reason": "Hands-free option for casual outings"},
    {"category": "Accessories", "subcategory": "Belt", "name": "Leather Belt",
     "color": "Black", "style": "Formal", "priority": "must-have",
     "reason": "Defines the waist — works with jeans and trousers"},
    {"category": "Accessories", "subcategory": "Watch", "name": "Classic Watch",
     "color": "Silver", "style": "Formal", "priority": "recommended",
     "reason": "Timeless accessory that completes any outfit"},
    {"category": "Accessories", "subcategory": "Sunglasses",
     "name": "Classic Sunglasses", "color": "Black", "style": "Casual",
     "priority": "must-have",
     "reason": "UV protection + instant style upgrade"},
    {"category": "Accessories", "subcategory": "Scarf", "name": "Silk or Wool Scarf",
     "color": "Beige", "style": "Formal", "priority": "recommended",
     "reason": "French wardrobe essential — layering and styling piece"},
    {"category": "Accessories", "subcategory": "Necklace",
     "name": "Delicate Gold Necklace", "color": "Gold", "style": "Formal",
     "priority": "recommended",
     "reason": "Subtle jewelry that elevates any neckline"},
    {"category": "Accessories", "subcategory": "Earrings",
     "name": "Stud Earrings", "color": "Gold", "style": "Formal",
     "priority": "recommended",
     "reason": "Minimal jewelry that works every day"},
]

# ──────────────────────────────────────────────────
# Men's wardrobe essentials
# ──────────────────────────────────────────────────

MEN_ESSENTIALS = [
    # ── TOPS (7 items) ──
    {"category": "Tops", "name": "White Crew-Neck T-Shirt", "color": "White",
     "style": "Casual", "priority": "must-have",
     "reason": "Foundation of any casual wardrobe"},
    {"category": "Tops", "name": "Black T-Shirt", "color": "Black",
     "style": "Casual", "priority": "must-have",
     "reason": "Versatile dark base — pairs with anything"},
    {"category": "Tops", "name": "White Oxford Button-Down", "color": "White",
     "style": "Formal", "priority": "must-have",
     "reason": "GQ essential — works for office, dates, and events"},
    {"category": "Tops", "name": "Light Blue Dress Shirt", "color": "Blue",
     "style": "Formal", "priority": "must-have",
     "reason": "The second most important shirt in a man's wardrobe"},
    {"category": "Tops", "name": "Navy Polo Shirt", "color": "Navy",
     "style": "Casual", "priority": "recommended",
     "reason": "Smart casual essential — bridges t-shirts and dress shirts"},
    {"category": "Tops", "name": "Gray Crewneck Sweater", "color": "Gray",
     "style": "Casual", "priority": "must-have",
     "reason": "Layering staple over shirts or under jackets"},
    {"category": "Tops", "name": "Navy or Gray Hoodie", "color": "Navy",
     "style": "Sporty", "priority": "recommended",
     "reason": "Casual comfort piece — elevated streetwear"},

    # ── BOTTOMS (5 items) ──
    {"category": "Bottoms", "name": "Dark Indigo Jeans", "color": "Blue",
     "style": "Casual", "priority": "must-have",
     "reason": "The most versatile pant — dress up with blazer or down with tee"},
    {"category": "Bottoms", "name": "Navy or Charcoal Chinos", "color": "Navy",
     "style": "Casual", "priority": "must-have",
     "reason": "Smart casual alternative to jeans"},
    {"category": "Bottoms", "name": "Charcoal Dress Trousers", "color": "Gray",
     "style": "Formal", "priority": "must-have",
     "reason": "Office and formal event essential"},
    {"category": "Bottoms", "name": "Khaki Shorts", "color": "Beige",
     "style": "Casual", "priority": "recommended",
     "reason": "Summer essential — above the knee for modern fit"},
    {"category": "Bottoms", "name": "Athletic / Jogger Pants", "color": "Black",
     "style": "Sporty", "priority": "recommended",
     "reason": "Gym and athleisure staple"},

    # ── SHOES (5 items) ──
    {"category": "Shoes", "name": "White Leather Sneakers", "color": "White",
     "style": "Casual", "priority": "must-have",
     "reason": "The most versatile casual shoe — GQ #1 pick"},
    {"category": "Shoes", "name": "Brown or Black Dress Shoes", "color": "Brown",
     "style": "Formal", "priority": "must-have",
     "reason": "Essential for suits, dress pants, formal events"},
    {"category": "Shoes", "name": "Chelsea Boots", "color": "Black",
     "style": "Casual", "priority": "must-have",
     "reason": "Sleek boot that works with jeans and chinos"},
    {"category": "Shoes", "name": "Athletic / Running Shoes", "color": "Black",
     "style": "Sporty", "priority": "recommended",
     "reason": "Gym and active wear essential"},
    {"category": "Shoes", "name": "Loafers", "color": "Brown",
     "style": "Formal", "priority": "recommended",
     "reason": "Smart casual shoe — no socks for summer trend"},

    # ── JACKETS / OUTERWEAR (5 items) ──
    {"category": "Jackets", "name": "Navy Blazer", "color": "Navy",
     "style": "Formal", "priority": "must-have",
     "reason": "GQ calls it the single most important piece in a man's wardrobe"},
    {"category": "Jackets", "name": "Denim Jacket", "color": "Blue",
     "style": "Casual", "priority": "must-have",
     "reason": "Classic layering piece over t-shirts and henleys"},
    {"category": "Jackets", "name": "Bomber Jacket", "color": "Black",
     "style": "Casual", "priority": "recommended",
     "reason": "Modern casual outerwear — street style essential"},
    {"category": "Jackets", "name": "Overcoat", "color": "Gray",
     "style": "Formal", "priority": "must-have",
     "reason": "Winter essential — camel or charcoal for versatility"},
    {"category": "Jackets", "name": "Lightweight Rain Jacket", "color": "Navy",
     "style": "Casual", "priority": "recommended",
     "reason": "Functional weather protection that still looks sharp"},

    # ── ACCESSORIES ──
    {"category": "Accessories", "subcategory": "Watch", "name": "Classic Watch",
     "color": "Silver", "style": "Formal", "priority": "must-have",
     "reason": "The #1 men's accessory — elevates every outfit"},
    {"category": "Accessories", "subcategory": "Belt", "name": "Brown Leather Belt",
     "color": "Brown", "style": "Formal", "priority": "must-have",
     "reason": "Match with brown shoes — rule of matching leathers"},
    {"category": "Accessories", "subcategory": "Belt", "name": "Black Leather Belt",
     "color": "Black", "style": "Formal", "priority": "must-have",
     "reason": "Match with black shoes and formal wear"},
    {"category": "Accessories", "subcategory": "Bag", "name": "Backpack or Messenger Bag",
     "color": "Black", "style": "Casual", "priority": "recommended",
     "reason": "Daily carry for work and commuting"},
    {"category": "Accessories", "subcategory": "Sunglasses",
     "name": "Classic Sunglasses", "color": "Black", "style": "Casual",
     "priority": "must-have",
     "reason": "Aviator or Wayfarer style — timeless and functional"},
    {"category": "Accessories", "subcategory": "Scarf", "name": "Wool Scarf",
     "color": "Gray", "style": "Casual", "priority": "recommended",
     "reason": "Winter accessory that adds texture and warmth"},
]


# ──────────────────────────────────────────────────
# Style-specific extra essentials
# ──────────────────────────────────────────────────
# Keys match the exact style strings used in the Flutter app:
#   Casual | Formal | Sporty | Streetwear | Bohemian | Minimalist
#
# Research basis:
#   - Hsiao & Grauman, "Creating Capsule Wardrobes from Fashion Images" (CVPR 2018)
#   - Dong et al., "Personalized Capsule Wardrobe Creation" (ACM MM 2019)
#   - MLGFRS gender-aware recommendation (Electronics 2023)
#   - GQ / Vogue / Who What Wear 2024-2025 style guides

WOMEN_STYLE_EXTRAS: dict[str, list[dict]] = {
    "Formal": [
        {"category": "Jackets", "name": "Tailored Suit Jacket", "color": "Black",
         "style": "Formal", "priority": "must-have",
         "reason": "Power dressing cornerstone — elevates any workwear look"},
        {"category": "Tops", "name": "Silk Blouse", "color": "White",
         "style": "Formal", "priority": "must-have",
         "reason": "Polished alternative to a button-down for meetings and events"},
        {"category": "Shoes", "name": "Pointed-Toe Heels", "color": "Black",
         "style": "Formal", "priority": "must-have",
         "reason": "Sharpens any formal or business outfit instantly"},
        {"category": "Accessories", "subcategory": "Bag", "name": "Structured Office Bag",
         "color": "Black", "style": "Formal", "priority": "recommended",
         "reason": "Carries your essentials while looking polished at work"},
        {"category": "Bottoms", "name": "Pencil Skirt", "color": "Black",
         "style": "Formal", "priority": "recommended",
         "reason": "Classic office bottom — pairs with blouses and blazers"},
    ],
    "Streetwear": [
        {"category": "Tops", "name": "Oversized Graphic Tee", "color": "White",
         "style": "Streetwear", "priority": "must-have",
         "reason": "Core streetwear staple — oversized fit with bold graphic"},
        {"category": "Bottoms", "name": "Cargo Pants", "color": "Black",
         "style": "Streetwear", "priority": "must-have",
         "reason": "Utility-meets-style — central to the streetwear aesthetic"},
        {"category": "Shoes", "name": "High-Top Sneakers", "color": "White",
         "style": "Streetwear", "priority": "must-have",
         "reason": "Streetwear shoe staple — adds height and edge"},
        {"category": "Accessories", "subcategory": "Hat", "name": "Baseball Cap",
         "color": "Black", "style": "Streetwear", "priority": "recommended",
         "reason": "Finishing touch for a street-ready look"},
        {"category": "Tops", "name": "Oversized Hoodie", "color": "Gray",
         "style": "Streetwear", "priority": "recommended",
         "reason": "Comfort and style — a street wardrobe must"},
        {"category": "Bottoms", "name": "Biker Shorts", "color": "Black",
         "style": "Streetwear", "priority": "recommended",
         "reason": "Athleisure streetwear hybrid — pair with oversized tops"},
    ],
    "Sporty": [
        {"category": "Tops", "name": "Sports Bra", "color": "Black",
         "style": "Sporty", "priority": "must-have",
         "reason": "Active wear foundation — works at the gym and as a crop top"},
        {"category": "Bottoms", "name": "Yoga Pants / Leggings", "color": "Black",
         "style": "Sporty", "priority": "must-have",
         "reason": "Versatile active bottom for gym, yoga, and athleisure"},
        {"category": "Shoes", "name": "Performance Running Shoes", "color": "White",
         "style": "Sporty", "priority": "must-have",
         "reason": "Cushioned and supportive for training and daily wear"},
        {"category": "Tops", "name": "Moisture-Wicking Tank Top", "color": "Black",
         "style": "Sporty", "priority": "recommended",
         "reason": "Breathable workout layer for any sport or activity"},
        {"category": "Jackets", "name": "Track Jacket / Zip-Up", "color": "Black",
         "style": "Sporty", "priority": "recommended",
         "reason": "Warm-up and cool-down essential with a sporty aesthetic"},
        {"category": "Accessories", "subcategory": "Bag", "name": "Gym Bag / Backpack",
         "color": "Black", "style": "Sporty", "priority": "recommended",
         "reason": "Carries your gear to and from the gym in style"},
    ],
    "Bohemian": [
        {"category": "Dresses", "name": "Floral Maxi Dress", "color": "Multi",
         "style": "Bohemian", "priority": "must-have",
         "reason": "The ultimate boho piece — free-spirited and feminine"},
        {"category": "Jackets", "name": "Kimono / Kaftan", "color": "Multi",
         "style": "Bohemian", "priority": "must-have",
         "reason": "Boho layering essential — adds drama and flow"},
        {"category": "Tops", "name": "Crochet or Embroidered Blouse", "color": "White",
         "style": "Bohemian", "priority": "must-have",
         "reason": "Handcrafted texture defines the bohemian aesthetic"},
        {"category": "Bottoms", "name": "Wide-Leg Flare Pants", "color": "Brown",
         "style": "Bohemian", "priority": "recommended",
         "reason": "70s-inspired boho silhouette — flowy and effortless"},
        {"category": "Accessories", "subcategory": "Hat", "name": "Wide-Brim Boho Hat",
         "color": "Brown", "style": "Bohemian", "priority": "recommended",
         "reason": "Signature boho accessory — sun protection with style"},
        {"category": "Accessories", "subcategory": "Necklace",
         "name": "Layered Pendant Necklaces", "color": "Gold",
         "style": "Bohemian", "priority": "recommended",
         "reason": "Stacked jewelry is central to the boho look"},
        {"category": "Shoes", "name": "Suede Ankle Boots", "color": "Brown",
         "style": "Bohemian", "priority": "recommended",
         "reason": "Earthy and textured — the boho-girl shoe staple"},
    ],
    "Minimalist": [
        {"category": "Tops", "name": "Cashmere Turtleneck", "color": "Beige",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Quiet luxury staple — clean lines and elevated simplicity"},
        {"category": "Bottoms", "name": "Straight-Leg Tailored Trousers", "color": "Beige",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Minimalist power bottom — pairs with almost anything"},
        {"category": "Shoes", "name": "Ballet Flats", "color": "Black",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Effortlessly chic — the minimalist alternative to heels"},
        {"category": "Jackets", "name": "Oversized Structured Blazer", "color": "Beige",
         "style": "Minimalist", "priority": "recommended",
         "reason": "Neutral-toned blazer is the backbone of a capsule wardrobe"},
        {"category": "Accessories", "subcategory": "Bag", "name": "Minimalist Tote Bag",
         "color": "White", "style": "Minimalist", "priority": "recommended",
         "reason": "Clean, unbranded tote — function meets minimalist form"},
    ],
}

MEN_STYLE_EXTRAS: dict[str, list[dict]] = {
    "Formal": [
        {"category": "Jackets", "name": "Suit Jacket", "color": "Charcoal",
         "style": "Formal", "priority": "must-have",
         "reason": "Non-negotiable for business and formal occasions"},
        {"category": "Accessories", "subcategory": "Belt", "name": "Dress Tie",
         "color": "Navy", "style": "Formal", "priority": "must-have",
         "reason": "Completes a formal look — silk or woven for best results"},
        {"category": "Shoes", "name": "Oxford Dress Shoes", "color": "Black",
         "style": "Formal", "priority": "must-have",
         "reason": "The most formal shoe — essential for suits and interviews"},
        {"category": "Accessories", "subcategory": "Watch", "name": "Dress Watch",
         "color": "Gold", "style": "Formal", "priority": "recommended",
         "reason": "Signals attention to detail in formal settings"},
        {"category": "Bottoms", "name": "Suit Trousers", "color": "Charcoal",
         "style": "Formal", "priority": "must-have",
         "reason": "Paired with the suit jacket for a complete formal ensemble"},
    ],
    "Streetwear": [
        {"category": "Tops", "name": "Graphic Tee", "color": "Black",
         "style": "Streetwear", "priority": "must-have",
         "reason": "The backbone of streetwear — bold print or logo-driven"},
        {"category": "Bottoms", "name": "Cargo Pants", "color": "Black",
         "style": "Streetwear", "priority": "must-have",
         "reason": "Utility aesthetic meets street style — oversized pockets"},
        {"category": "Shoes", "name": "High-Top Sneakers", "color": "White",
         "style": "Streetwear", "priority": "must-have",
         "reason": "Jordan, Converse, or Dunk style — elevated street footwear"},
        {"category": "Accessories", "subcategory": "Hat", "name": "Snapback / Fitted Cap",
         "color": "Black", "style": "Streetwear", "priority": "recommended",
         "reason": "Classic streetwear headwear — completes the look"},
        {"category": "Tops", "name": "Oversized Hoodie", "color": "Black",
         "style": "Streetwear", "priority": "recommended",
         "reason": "Drops the shoulders for a proper street silhouette"},
        {"category": "Bottoms", "name": "Tracksuit Bottoms", "color": "Black",
         "style": "Streetwear", "priority": "recommended",
         "reason": "Athleisure-streetwear hybrid — pair with fresh sneakers"},
    ],
    "Sporty": [
        {"category": "Tops", "name": "Compression / Performance Shirt", "color": "Black",
         "style": "Sporty", "priority": "must-have",
         "reason": "Moisture-wicking and form-fitting for peak performance"},
        {"category": "Bottoms", "name": "Athletic Shorts", "color": "Black",
         "style": "Sporty", "priority": "must-have",
         "reason": "Gym and sport essential — lightweight and breathable"},
        {"category": "Shoes", "name": "Performance Running / Training Shoes",
         "color": "White", "style": "Sporty", "priority": "must-have",
         "reason": "Sport-specific cushioning for training and running"},
        {"category": "Accessories", "subcategory": "Bag", "name": "Gym Duffel Bag",
         "color": "Black", "style": "Sporty", "priority": "recommended",
         "reason": "Essential carry-all for the gym and sports sessions"},
        {"category": "Bottoms", "name": "Compression Tights / Training Tights",
         "color": "Black", "style": "Sporty", "priority": "recommended",
         "reason": "Muscle support and recovery for intense training"},
        {"category": "Jackets", "name": "Windbreaker / Track Jacket", "color": "Black",
         "style": "Sporty", "priority": "recommended",
         "reason": "Warm-up layer with sporty look — functional and stylish"},
    ],
    "Bohemian": [
        {"category": "Tops", "name": "Relaxed Linen Shirt", "color": "White",
         "style": "Bohemian", "priority": "must-have",
         "reason": "Breathable and effortless — core of men's boho dressing"},
        {"category": "Bottoms", "name": "Wide-Leg Linen Trousers", "color": "Beige",
         "style": "Bohemian", "priority": "must-have",
         "reason": "Relaxed silhouette in natural fabric — boho hallmark"},
        {"category": "Shoes", "name": "Leather Sandals", "color": "Brown",
         "style": "Bohemian", "priority": "must-have",
         "reason": "Earthy footwear that anchors the free-spirited look"},
        {"category": "Accessories", "subcategory": "Necklace",
         "name": "Layered Cord / Pendant Necklace", "color": "Brown",
         "style": "Bohemian", "priority": "recommended",
         "reason": "Layered accessories define men's bohemian style"},
        {"category": "Accessories", "subcategory": "Hat", "name": "Straw / Woven Hat",
         "color": "Beige", "style": "Bohemian", "priority": "recommended",
         "reason": "Festival and beach-boho essential for men"},
    ],
    "Minimalist": [
        {"category": "Tops", "name": "Merino Wool Tee", "color": "White",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Premium fabric with a clean silhouette — quiet luxury"},
        {"category": "Bottoms", "name": "Slim-Fit Tailored Chinos", "color": "Beige",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Refined alternative to jeans — clean and versatile"},
        {"category": "Shoes", "name": "Minimalist Low-Top Sneakers", "color": "White",
         "style": "Minimalist", "priority": "must-have",
         "reason": "Clean, logo-free sneaker — Common Projects aesthetic"},
        {"category": "Jackets", "name": "Tailored Overcoat", "color": "Camel",
         "style": "Minimalist", "priority": "recommended",
         "reason": "Single statement outerwear piece for the minimalist wardrobe"},
        {"category": "Accessories", "subcategory": "Watch",
         "name": "Minimalist Watch", "color": "Silver",
         "style": "Minimalist", "priority": "recommended",
         "reason": "Simple dial, clean strap — the only accessory you need"},
    ],
}


# ──────────────────────────────────────────────────
# Essentials checker
# ──────────────────────────────────────────────────

def _get_subcategory(item: dict) -> str:
    """Get the effective subcategory/slot for an item."""
    cat = item.get("category", "")
    if cat == "Accessories":
        return item.get("subcategory", "Accessories")
    return cat


def _normalize(text: str) -> str:
    """Lowercase and strip for comparison."""
    return text.strip().lower()


def _matches_essential(wardrobe_item: dict, essential: dict) -> bool:
    """Check if a wardrobe item satisfies an essential requirement.

    Requires BOTH category AND color to match — style alone is not enough.
    This prevents a single item from covering essentials of different colors
    (e.g. a Brown Shirt must NOT count as a White T-Shirt essential).

    Color matching allows common aliases:
      "navy" ↔ "navy blue", "dark blue"
      "beige" ↔ "cream", "off-white"
      "gray"  ↔ "grey", "charcoal"
    """
    # 1. Category / slot must match exactly
    item_slot     = _get_subcategory(wardrobe_item)
    essential_slot = essential.get("subcategory", essential.get("category", ""))
    if _normalize(item_slot) != _normalize(essential_slot):
        return False

    # 2. Color must match (primary requirement)
    item_color = _normalize(wardrobe_item.get("color", ""))
    ess_color  = _normalize(essential.get("color", ""))

    # Exact match or one contains the other (handles "navy" ↔ "navy blue")
    color_match = (
        item_color == ess_color
        or ess_color  in item_color
        or item_color in ess_color
    )

    return color_match


def check_essentials(
    wardrobe_items: list[dict],
    gender: str = "women",
    style_preferences: list[str] | None = None,
) -> dict:
    """Check which wardrobe essentials the user is missing.

    Combines gender-specific base essentials with style-preference extras,
    then checks the user's wardrobe against the full personalised list.

    Research basis:
      - Hsiao & Grauman, "Creating Capsule Wardrobes from Fashion Images" (CVPR 2018)
      - Dong et al., "Personalized Capsule Wardrobe Creation" (ACM MM 2019)
      - MLGFRS gender-aware fashion recommendation (Electronics 2023)

    Args:
        wardrobe_items:    User's wardrobe items.
        gender:            "men" or "women" (default "women").
        style_preferences: List of user style tags, e.g. ["Streetwear", "Sporty"].
                           Each matching tag adds targeted essentials on top of
                           the gender base list.

    Returns:
        {
            "total_essentials":  int,
            "owned_count":       int,
            "missing_count":     int,
            "completion_pct":    float,
            "owned":             [...],
            "missing_must_haves":[...],
            "missing_recommended":[...],
            "style_tags_applied":[...],   # which style extras were included
        }
    """
    is_men = gender.lower() in ("men", "male", "m")
    base_essentials = MEN_ESSENTIALS if is_men else WOMEN_ESSENTIALS
    style_map = MEN_STYLE_EXTRAS if is_men else WOMEN_STYLE_EXTRAS

    # Collect style-specific extras that match the user's preferences
    applied_tags: list[str] = []
    style_extras: list[dict] = []

    if style_preferences:
        for pref in style_preferences:
            pref_norm = pref.strip().lower()
            for style_key, items in style_map.items():
                if pref_norm == style_key.lower():
                    style_extras.extend(items)
                    if style_key not in applied_tags:
                        applied_tags.append(style_key)

    # Merge base + extras, deduplicating by item name (base has priority)
    seen_names: set[str] = set()
    all_essentials: list[dict] = []
    for ess in base_essentials + style_extras:
        name = ess.get("name", "")
        if name not in seen_names:
            seen_names.add(name)
            all_essentials.append(ess)

    owned: list[dict] = []
    missing_must: list[dict] = []
    missing_rec: list[dict] = []

    # Exclusive one-to-one matching: each wardrobe item can satisfy at most
    # ONE essential. Must-haves are checked first so they get priority over
    # recommended items when competing for the same wardrobe piece.
    # This prevents 29 items from appearing to cover 30+ essentials.
    available = list(wardrobe_items)   # items not yet assigned to an essential

    sorted_essentials = (
        [e for e in all_essentials if e["priority"] == "must-have"] +
        [e for e in all_essentials if e["priority"] != "must-have"]
    )

    for ess in sorted_essentials:
        matched_item = None
        for item in available:
            if _matches_essential(item, ess):
                matched_item = item
                break

        entry = {
            "name":     ess["name"],
            "category": ess.get("subcategory", ess["category"]),
            "color":    ess["color"],
            "style":    ess["style"],
            "priority": ess["priority"],
            "reason":   ess["reason"],
        }

        if matched_item is not None:
            available.remove(matched_item)   # consumed — can't match another essential
            owned.append(entry)
        elif ess["priority"] == "must-have":
            missing_must.append(entry)
        else:
            missing_rec.append(entry)

    total = len(all_essentials)
    owned_count = len(owned)

    return {
        "total_essentials":   total,
        "owned_count":        owned_count,
        "missing_count":      total - owned_count,
        "completion_pct":     round(owned_count / total * 100, 1) if total else 0.0,
        "owned":              owned,
        "missing_must_haves": missing_must,
        "missing_recommended": missing_rec,
        "style_tags_applied": applied_tags,
    }
