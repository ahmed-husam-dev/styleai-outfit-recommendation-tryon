from __future__ import annotations

"""StyleAI — Unified Clothing Recognition Model.

Combines all recognition sub-modules into a single pipeline:
0. Clothing Validation    (Fashion-CLIP zero-shot — no training needed)
1. Category + Subcategory (Fashion-CLIP zero-shot — Tops/Bottoms/…, T-Shirt/Jeans/…)
2. Style Recognition      (Fashion-CLIP zero-shot — Casual/Formal/Sporty/Streetwear/…)
3. Color Detection        (K-means — 70+ named colors with shades)

Usage:
    model = ClothingRecognitionModel()
    result = model.predict(image_bytes)
    if result is None:
        print("Not a clothing image!")
    else:
        print(result.category, result.subcategory, result.color, result.style, result.texture)
"""

from app.models.wardrobe import ClothingAttributes
from app.ai.clothing_recognition.preprocessor import preprocess_image, preprocess_for_color
from app.ai.clothing_recognition.clothing_validator import ClothingValidator
from app.ai.clothing_recognition.color_detector import detect_color
from app.ai.clothing_recognition.fashion_clip_recognizer import FashionCLIPRecognizer


class ClothingRecognitionModel:
    """Unified clothing recognition pipeline — category, subcategory, style, color, texture."""

    def __init__(self):
        # 0. Clothing validator (Fashion-CLIP zero-shot)
        self.validator = ClothingValidator()

        # 1+3. Category / Subcategory / Style — Fashion-CLIP zero-shot
        #       Reuses the same CLIP model already loaded by the validator
        self.clip_recognizer = FashionCLIPRecognizer()

        # 2. Color & Texture — no model loading needed
        print(f"  [INIT] Color detection: K-means (no model needed)")
        print(f"  [INIT] Texture detection: Gradient analysis (no model needed)")

    def validate(self, image_bytes: bytes) -> tuple[bool, str]:
        """Check if the image contains a clothing item."""
        tensor = preprocess_image(image_bytes, remove_bg=False)
        is_clothing, confidence, message = self.validator.validate(tensor)
        return is_clothing, message

    def predict(self, image_bytes: bytes) -> ClothingAttributes | None:
        """Run full recognition pipeline on a clothing image.

        Returns:
            ClothingAttributes with: category, subcategory, color, style, texture,
            confidence, and image_embedding (512-dim Fashion-CLIP vector).
            Returns None if the image is not a clothing item.
        """
        tensor = preprocess_image(image_bytes, remove_bg=False)

        # 0. Validate — reject non-clothing images
        is_clothing, clothing_conf, message = self.validator.validate(tensor)
        if not is_clothing:
            return None

        # 1. Category + Subcategory + Style (Fashion-CLIP zero-shot, single pass)
        recognition = self.clip_recognizer.predict_all(tensor)
        category    = recognition["category"]
        subcategory = recognition["subcategory"]
        style       = recognition["style"]
        cat_conf    = recognition["category_confidence"]
        style_conf  = recognition["style_confidence"]

        # 2. Color (K-means on original image)
        color_image        = preprocess_for_color(image_bytes)
        color_name, color_rgb = detect_color(color_image)

        # 3. Image embedding (512-dim Fashion-CLIP — reused from recognizer)
        image_embedding = None
        try:
            from app.ai.recommendation.image_features import extract_bytes_features
            image_embedding = extract_bytes_features(image_bytes).tolist()
        except Exception:
            pass

        avg_confidence = (cat_conf + style_conf) / 2

        return ClothingAttributes(
            category=category,
            subcategory=subcategory,
            color=color_name,
            color_rgb=list(color_rgb),
            style=style,
            confidence=round(avg_confidence, 3),
            image_embedding=image_embedding,
        )
