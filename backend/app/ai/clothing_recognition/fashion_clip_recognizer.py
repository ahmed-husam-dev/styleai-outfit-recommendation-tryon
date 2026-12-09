"""StyleAI — Fashion-CLIP Zero-Shot Recognizer.

Replaces the trained MobileNetV3 category + style classifiers with
Fashion-CLIP (patrickjohncyh/fashion-clip) zero-shot text-image classification.

Fashion-CLIP was fine-tuned on Farfetch fashion data — it deeply understands
garment types, styles, and fashion semantics without any extra training.

What it detects:
  1. Category   → Tops / Bottoms / Dresses / Shoes / Jackets / Accessories
  2. Subcategory → e.g. T-Shirt, Jeans, Sneakers, Football Boots, Blazer …
  3. Style       → Casual / Formal / Sporty / Streetwear / Bohemian / Minimalist

All labels match the Flutter subcategory lists exactly so AI predictions
can pre-fill the dropdowns in the app.
"""
from __future__ import annotations

import torch

# ── Category definitions ───────────────────────────────────────────────────────

CATEGORIES = ["Tops", "Bottoms", "Dresses", "Shoes", "Jackets", "Accessories"]

# Rich descriptive prompts — Fashion-CLIP responds better to detailed text
_CATEGORY_PROMPTS = {
    "Tops":        "a shirt, t-shirt, top, blouse, polo, sweater, hoodie, or sweatshirt worn on the upper body",
    "Bottoms":     "pants, jeans, trousers, shorts, skirt, leggings, or sweatpants worn on the lower body",
    "Dresses":     "a dress, gown, maxi dress, mini dress, or jumpsuit",
    "Shoes":       "shoes, sneakers, boots, heels, sandals, loafers, or any footwear",
    "Jackets":     "a jacket, coat, blazer, hoodie, cardigan, puffer, or outerwear",
    "Accessories": "an accessory such as a bag, hat, belt, scarf, watch, sunglasses, or jewellery",
}

# ── Subcategory definitions (mirrors Flutter _kSubcategoriesMen + Women) ──────

_SUBCATEGORY_PROMPTS: dict[str, dict[str, str]] = {
    "Tops": {
        "T-Shirt":    "a plain or graphic t-shirt or tee",
        "Shirt":      "a button-up, collared, or dress shirt",
        "Polo":       "a polo shirt with a collar and buttons",
        "Blouse":     "a women's blouse or feminine top",
        "Sweater":    "a knitted sweater or pullover",
        "Hoodie":     "a hoodie or zip-up sweatshirt with a hood",
        "Tank Top":   "a sleeveless tank top or singlet",
        "Crop Top":   "a short crop top that shows the midriff",
        "Turtleneck": "a turtleneck or roll-neck top",
        "Jersey":     "a sports jersey or team jersey",
        "Sports Top": "a sports top, athletic top, or performance shirt",
        "Sports Bra": "a sports bra or athletic bra",
        "Vest":       "a vest or waistcoat",
    },
    "Bottoms": {
        "Jeans":              "denim jeans — blue, black, or coloured",
        "Trousers":           "dress trousers or formal pants",
        "Shorts":             "casual or sport shorts",
        "Skirt":              "a skirt — pencil, A-line, or pleated",
        "Mini Skirt":         "a short mini skirt",
        "Maxi Skirt":         "a long maxi skirt",
        "Leggings":           "leggings or tight-fitting stretch pants",
        "Sweatpants":         "sweatpants or jogger-style pants",
        "Chinos":             "chino pants or khaki trousers",
        "Joggers":            "jogger pants with elastic cuffs",
        "Tracksuit Bottoms":  "tracksuit bottoms or track pants",
        "Compression Pants":  "compression tights or base-layer pants",
        "Cargo Pants":        "cargo pants with multiple pockets",
    },
    "Dresses": {
        "Maxi Dress":   "a long maxi dress",
        "Mini Dress":   "a short mini dress",
        "Midi Dress":   "a mid-length midi dress",
        "Casual Dress": "a casual everyday dress",
        "Formal Dress": "a formal or evening dress",
        "Bodycon":      "a tight bodycon or fitted dress",
        "Wrap Dress":   "a wrap-style dress with a tie waist",
        "Sundress":     "a light, flowy sundress",
        "Shirt Dress":  "a shirt dress or shirtwaist dress",
    },
    "Shoes": {
        "Sneakers":          "casual sneakers or trainers",
        "Boots":             "ankle boots or short boots",
        "Loafers":           "loafers or slip-on dress shoes",
        "Sandals":           "open sandals with straps",
        "Heels":             "high heels or stilettos",
        "Dress Shoes":       "formal dress shoes or oxfords",
        "Slip-ons":          "slip-on shoes without laces",
        "Mules":             "backless mule shoes",
        "Ballet Flats":      "flat ballet shoes",
        "Wedges":            "wedge-heeled shoes",
        "Platform Shoes":    "platform shoes with a thick sole",
        "Running Shoes":     "running shoes or performance trainers",
        "Football Boots":    "football boots or soccer cleats with studs",
        "Basketball Shoes":  "high-top basketball shoes",
        "Training Shoes":    "cross-training or gym shoes",
        "Flip Flops":        "flip flops or thong sandals",
        "Slippers":          "indoor slippers or house shoes",
        "Hiking Boots":      "rugged hiking boots or trail boots",
        "Oxford Shoes":      "classic Oxford lace-up shoes",
        "Ankle Boots":       "ankle-length boots",
        "Knee-High Boots":   "tall knee-high boots",
    },
    "Jackets": {
        "Blazer":         "a tailored blazer or sport coat",
        "Coat":           "a long overcoat or winter coat",
        "Denim Jacket":   "a denim or jean jacket",
        "Puffer":         "a quilted puffer or down jacket",
        "Windbreaker":    "a lightweight windbreaker or shell jacket",
        "Cardigan":       "a knitted cardigan or open-front sweater",
        "Leather Jacket": "a leather or faux-leather jacket",
        "Track Jacket":   "a track jacket or athletic zip-up",
        "Gilet":          "a sleeveless gilet or body warmer",
        "Bomber Jacket":  "a bomber or flight jacket",
        "Trench Coat":    "a trench coat or belted overcoat",
    },
    "Accessories": {
        "Watch":         "a wristwatch",
        "Bag":           "a shoulder bag, tote bag, or handbag",
        "Backpack":      "a backpack or rucksack",
        "Handbag":       "a women's handbag or purse",
        "Clutch":        "a clutch bag or evening bag",
        "Belt":          "a belt or waist belt",
        "Necklace":      "a necklace or chain",
        "Ring":          "a ring or finger ring",
        "Sunglasses":    "sunglasses or eyewear",
        "Hat":           "a hat, fedora, or beanie",
        "Cap":           "a baseball cap or snapback",
        "Bracelet":      "a bracelet or bangle",
        "Scarf":         "a scarf or neck scarf",
        "Wallet":        "a wallet or card holder",
        "Gloves":        "gloves or mittens",
        "Socks":         "socks or ankle socks",
        "Tie":           "a necktie or bow tie",
        "Pocket Square": "a pocket square or handkerchief",
        "Earrings":      "earrings or ear jewellery",
        "Hairband":      "a hairband, headband, or hair accessory",
        "Anklet":        "an anklet or ankle bracelet",
    },
}

# ── Style definitions ──────────────────────────────────────────────────────────

STYLES = ["Casual", "Formal", "Sporty", "Streetwear", "Bohemian", "Minimalist"]

_STYLE_PROMPTS = {
    "Casual":     "casual, relaxed, everyday clothing for informal occasions",
    "Formal":     "formal, business, smart, or elegant clothing for professional occasions",
    "Sporty":     "sportswear, activewear, athletic or gym clothing",
    "Streetwear": "streetwear, urban fashion, hype or skate style",
    "Bohemian":   "bohemian, boho, hippie, or free-spirited style clothing",
    "Minimalist": "minimalist, clean, simple, monochrome, or understated clothing",
}


class FashionCLIPRecognizer:
    """Zero-shot clothing attribute recognizer using Fashion-CLIP.

    Detects: category, subcategory, style.
    Reuses the Fashion-CLIP model already loaded by ImageFeatureExtractor.
    """

    def __init__(self):
        self._clip_model     = None
        self._clip_processor = None
        self._device         = torch.device("cpu")
        self._available      = False
        self._load_clip()

    def _load_clip(self):
        try:
            from app.ai.recommendation.image_features import get_extractor
            extractor = get_extractor()
            if extractor.backend == "fashion-clip":
                self._clip_model     = extractor._clip_model
                self._clip_processor = extractor._clip_processor
                self._device         = extractor.device
                self._available      = True
                print("  [FashionCLIPRecognizer] Zero-shot recognition ready ✓")
            else:
                print("  [FashionCLIPRecognizer] Fashion-CLIP not available — using fallback classifiers")
        except Exception as e:
            print(f"  [FashionCLIPRecognizer] Load error ({e}) — using fallback classifiers")

    @property
    def available(self) -> bool:
        return self._available

    # ── Internal: score a set of prompts against an image ─────────────────────

    def _score_prompts(self, pil_image, prompts: list[str]) -> list[float]:
        """Return softmax probabilities for each prompt against the image."""
        inputs = self._clip_processor(
            text=prompts,
            images=pil_image,
            return_tensors="pt",
            padding=True,
        )
        inputs = {k: v.to(self._device) for k, v in inputs.items()}
        with torch.no_grad():
            outputs = self._clip_model(**inputs)
            logits  = outputs.logits_per_image.squeeze(0)   # (num_prompts,)
            probs   = torch.softmax(logits, dim=0)
        return probs.cpu().tolist()

    def _tensor_to_pil(self, tensor: torch.Tensor):
        """Convert a preprocessed [1,3,224,224] tensor back to a PIL image."""
        from PIL import Image
        mean = torch.tensor([0.485, 0.456, 0.406]).view(3, 1, 1)
        std  = torch.tensor([0.229, 0.224, 0.225]).view(3, 1, 1)
        img  = tensor.squeeze(0).cpu() * std + mean
        img  = img.clamp(0, 1)
        return Image.fromarray((img.permute(1, 2, 0).numpy() * 255).astype("uint8"))

    # ── Public API ─────────────────────────────────────────────────────────────

    def predict_category(self, tensor: torch.Tensor) -> tuple[str, float]:
        """Predict main clothing category.

        Returns: (category_name, confidence)
        """
        if not self._available:
            return "Tops", 0.5

        pil_image = self._tensor_to_pil(tensor)
        labels    = list(_CATEGORY_PROMPTS.keys())
        prompts   = list(_CATEGORY_PROMPTS.values())
        probs     = self._score_prompts(pil_image, prompts)

        best_idx  = max(range(len(probs)), key=lambda i: probs[i])
        return labels[best_idx], probs[best_idx]

    def predict_subcategory(self, tensor: torch.Tensor, category: str) -> tuple[str, float]:
        """Predict subcategory within a given category.

        Returns: (subcategory_name, confidence)
        """
        if not self._available or category not in _SUBCATEGORY_PROMPTS:
            return "", 0.0

        pil_image = self._tensor_to_pil(tensor)
        sub_map   = _SUBCATEGORY_PROMPTS[category]
        labels    = list(sub_map.keys())
        prompts   = list(sub_map.values())
        probs     = self._score_prompts(pil_image, prompts)

        best_idx  = max(range(len(probs)), key=lambda i: probs[i])
        return labels[best_idx], probs[best_idx]

    def predict_style(self, tensor: torch.Tensor) -> tuple[str, float]:
        """Predict clothing style.

        Returns: (style_name, confidence)
        """
        if not self._available:
            return "Casual", 0.5

        pil_image = self._tensor_to_pil(tensor)
        labels    = list(_STYLE_PROMPTS.keys())
        prompts   = list(_STYLE_PROMPTS.values())
        probs     = self._score_prompts(pil_image, prompts)

        best_idx  = max(range(len(probs)), key=lambda i: probs[i])
        return labels[best_idx], probs[best_idx]

    def predict_all(self, tensor: torch.Tensor) -> dict:
        """Run category + subcategory + style in one call (reuses PIL image).

        Returns dict with: category, category_confidence,
                           subcategory, subcategory_confidence,
                           style, style_confidence
        """
        if not self._available:
            return {
                "category": "Tops", "category_confidence": 0.5,
                "subcategory": "",   "subcategory_confidence": 0.0,
                "style": "Casual",   "style_confidence": 0.5,
            }

        pil_image = self._tensor_to_pil(tensor)

        # 1. Category
        cat_labels  = list(_CATEGORY_PROMPTS.keys())
        cat_prompts = list(_CATEGORY_PROMPTS.values())
        cat_probs   = self._score_prompts(pil_image, cat_prompts)
        cat_idx     = max(range(len(cat_probs)), key=lambda i: cat_probs[i])
        category    = cat_labels[cat_idx]
        cat_conf    = cat_probs[cat_idx]

        # 2. Subcategory (within predicted category)
        sub_map    = _SUBCATEGORY_PROMPTS.get(category, {})
        if sub_map:
            sub_labels  = list(sub_map.keys())
            sub_prompts = list(sub_map.values())
            sub_probs   = self._score_prompts(pil_image, sub_prompts)
            sub_idx     = max(range(len(sub_probs)), key=lambda i: sub_probs[i])
            subcategory = sub_labels[sub_idx]
            sub_conf    = sub_probs[sub_idx]
        else:
            subcategory = ""
            sub_conf    = 0.0

        # 3. Style
        style_labels  = list(_STYLE_PROMPTS.keys())
        style_prompts = list(_STYLE_PROMPTS.values())
        style_probs   = self._score_prompts(pil_image, style_prompts)
        style_idx     = max(range(len(style_probs)), key=lambda i: style_probs[i])
        style         = style_labels[style_idx]
        style_conf    = style_probs[style_idx]

        return {
            "category":              category,
            "category_confidence":   cat_conf,
            "subcategory":           subcategory,
            "subcategory_confidence": sub_conf,
            "style":                 style,
            "style_confidence":      style_conf,
        }


# ── Global singleton ───────────────────────────────────────────────────────────
_recognizer: FashionCLIPRecognizer | None = None


def get_recognizer() -> FashionCLIPRecognizer:
    global _recognizer
    if _recognizer is None:
        _recognizer = FashionCLIPRecognizer()
    return _recognizer
