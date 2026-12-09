"""StyleAI — Clothing Image Validator (Fashion-CLIP Zero-Shot).

Uses Fashion-CLIP (patrickjohncyh/fashion-clip) — already loaded by the
recommendation engine — to do zero-shot text-image classification.

No training needed. Works on any image type, including out-of-distribution
images like waterfalls, plants, food, and documents.

Strategy: compare image embedding against two text prompts using cosine
similarity. If the clothing prompt wins by a sufficient margin → accept.
"""
from __future__ import annotations

import io
import torch
from PIL import Image

# Clothing prompt wins if its softmax probability exceeds this threshold.
# Fashion-CLIP is fashion-aware so even a simple prompt works well.
CLOTHING_THRESHOLD = 0.70   # 70% → clothing

_CLOTHING_PROMPTS = [
    "a photo of a clothing item such as a shirt, pants, dress, jacket, or shoes",
    "a garment or fashion accessory worn on the body",
    "a piece of clothing laid flat or worn by a person",
]

_NOT_CLOTHING_PROMPTS = [
    "a photo that is not clothing — food, nature, animal, building, document, or scene",
    "a landscape, plant, animal, food dish, or everyday object that is not a garment",
    "a screenshot, document, face, sky, or non-fashion image",
]


class ClothingValidator:
    """Validates whether an image contains a clothing item using Fashion-CLIP zero-shot."""

    def __init__(self):
        self._clip_model     = None
        self._clip_processor = None
        self._device         = torch.device("cpu")
        self._load_clip()

    def _load_clip(self):
        """Reuse Fashion-CLIP from the recommendation engine (already cached)."""
        try:
            from app.ai.recommendation.image_features import get_extractor
            extractor = get_extractor()
            if extractor.backend == "fashion-clip":
                self._clip_model     = extractor._clip_model
                self._clip_processor = extractor._clip_processor
                self._device         = extractor.device
                print("  [ClothingValidator] Using Fashion-CLIP zero-shot ✓")
            else:
                print("  [ClothingValidator] Fashion-CLIP not available — validator disabled (all images accepted)")
        except Exception as e:
            print(f"  [ClothingValidator] Could not load Fashion-CLIP ({e}) — validator disabled")

    def validate(self, tensor: torch.Tensor) -> tuple[bool, float, str]:
        """Check if image tensor contains a clothing item.

        Args:
            tensor: Preprocessed image tensor [1, 3, 224, 224].
                    We decode it back to a PIL image for CLIP's own processor.

        Returns:
            (is_clothing, confidence, message)
        """
        if self._clip_model is None:
            # Validator not available — pass everything through
            return True, 1.0, "Clothing detected (validator unavailable)"

        # Decode tensor back to PIL image for CLIP preprocessing
        # Reverse ImageNet normalisation
        mean = torch.tensor([0.485, 0.456, 0.406]).view(3, 1, 1)
        std  = torch.tensor([0.229, 0.224, 0.225]).view(3, 1, 1)
        img_t = tensor.squeeze(0).cpu() * std + mean
        img_t = img_t.clamp(0, 1)
        pil_image = Image.fromarray(
            (img_t.permute(1, 2, 0).numpy() * 255).astype("uint8")
        )

        all_prompts = _CLOTHING_PROMPTS + _NOT_CLOTHING_PROMPTS
        n_clothing  = len(_CLOTHING_PROMPTS)

        inputs = self._clip_processor(
            text=all_prompts,
            images=pil_image,
            return_tensors="pt",
            padding=True,
        )
        inputs = {k: v.to(self._device) for k, v in inputs.items()}

        with torch.no_grad():
            outputs       = self._clip_model(**inputs)
            # logits_per_image: [1, num_prompts]
            logits        = outputs.logits_per_image.squeeze(0)   # (num_prompts,)
            probs         = torch.softmax(logits, dim=0)           # normalised

        clothing_score     = probs[:n_clothing].sum().item()
        not_clothing_score = probs[n_clothing:].sum().item()

        is_clothing = clothing_score >= CLOTHING_THRESHOLD

        if is_clothing:
            message = f"Clothing detected (confidence: {clothing_score:.1%})"
        else:
            message = (
                "This image does not appear to contain a clothing item. "
                "Please upload a clear photo of a garment, shoe, or accessory."
            )

        return is_clothing, clothing_score, message
