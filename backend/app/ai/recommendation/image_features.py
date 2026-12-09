"""StyleAI — Image Feature Extractor using Fashion-CLIP.

Replaces generic MobileNetV3-ImageNet embeddings with Fashion-CLIP
(patrickjohncyh/fashion-clip), a CLIP model fine-tuned on Farfetch
fashion data. Fashion-CLIP understands style, aesthetic, and garment
compatibility — not just generic textures and edges.

Embedding dim: 512  (CLIP ViT-B/32 visual encoder, L2-normalised)

If Fashion-CLIP fails to load (network issue, etc.) it automatically
falls back to MobileNetV3-Small (576-dim) so the app never breaks.

Usage:
    extractor = ImageFeatureExtractor()

    vec  = extractor.extract(pil_image)            # → np.ndarray (512,)
    vec  = extractor.extract_from_bytes(img_bytes) # → np.ndarray (512,)
    vecs = extractor.extract_batch([img1, img2])   # → np.ndarray (N, 512)
"""

from __future__ import annotations

import io
import numpy as np
import torch
import torch.nn as nn
from PIL import Image

# ── Embedding dimension ────────────────────────────────────────────────────────
# Fashion-CLIP  → 512   (preferred)
# MobileNetV3   → 576   (fallback)
EMBEDDING_DIM  = 512
_FALLBACK_DIM  = 576

# ── Image preprocessing for MobileNetV3 fallback ──────────────────────────────
def _mobilenet_transform():
    from torchvision import transforms
    return transforms.Compose([
        transforms.Resize((224, 224)),
        transforms.ToTensor(),
        transforms.Normalize(mean=[0.485, 0.456, 0.406],
                             std=[0.229, 0.224, 0.225]),
    ])


class ImageFeatureExtractor:
    """Extracts visual embeddings from clothing images.

    Tries Fashion-CLIP first (512-dim, fashion-aware).
    Falls back to MobileNetV3-Small (576-dim) if Fashion-CLIP
    cannot be loaded.
    """

    def __init__(self):
        self.device = torch.device("cpu")
        self._dim   = EMBEDDING_DIM
        self._backend: str = "fashion-clip"

        self._load_fashion_clip()

    # ── Backend loading ────────────────────────────────────────────────────────

    def _load_fashion_clip(self):
        """Try to load Fashion-CLIP; fall back to MobileNetV3 on failure."""
        try:
            # ── SSL workaround for LibreSSL 2.8.3 on macOS ────────────
            # The system Python ships with an old LibreSSL that can't
            # validate modern certificates.  Try certifi first, then
            # fall back to disabling SSL verification as a last resort.
            import os
            import ssl
            try:
                import certifi
                os.environ.setdefault("SSL_CERT_FILE", certifi.where())
                os.environ.setdefault("REQUESTS_CA_BUNDLE", certifi.where())
            except ImportError:
                pass
            if not os.environ.get("SSL_CERT_FILE"):
                os.environ["CURL_CA_BUNDLE"] = ""
                try:
                    _create_unverified = ssl._create_unverified_context
                    ssl._create_default_https_context = _create_unverified
                except AttributeError:
                    pass

            from transformers import CLIPModel, CLIPProcessor
            print("  [ImageFeatures] Loading Fashion-CLIP "
                  "(patrickjohncyh/fashion-clip) ...")
            self._clip_model = CLIPModel.from_pretrained(
                "patrickjohncyh/fashion-clip"
            ).to(self.device)
            self._clip_processor = CLIPProcessor.from_pretrained(
                "patrickjohncyh/fashion-clip"
            )
            self._clip_model.eval()
            self._dim     = EMBEDDING_DIM   # 512
            self._backend = "fashion-clip"
            print("  [ImageFeatures] Fashion-CLIP loaded ✓  (512-dim embeddings)")
        except Exception as e:
            print(f"  [ImageFeatures] Fashion-CLIP failed ({e}). "
                  "Falling back to MobileNetV3-Small (576-dim).")
            self._load_mobilenet_fallback()

    def _load_mobilenet_fallback(self):
        """Load MobileNetV3-Small as backup feature extractor."""
        from torchvision import models
        backbone = models.mobilenet_v3_small(
            weights=models.MobileNet_V3_Small_Weights.IMAGENET1K_V1
        )
        self._mobilenet = nn.Sequential(
            backbone.features,
            backbone.avgpool,
            nn.Flatten(),
        ).to(self.device)
        self._mobilenet.eval()
        self._mobilenet_tf = _mobilenet_transform()
        self._dim     = _FALLBACK_DIM   # 576
        self._backend = "mobilenet"

    # ── Public API ─────────────────────────────────────────────────────────────

    @property
    def embedding_dim(self) -> int:
        return self._dim

    @property
    def backend(self) -> str:
        return self._backend

    def extract(self, image: Image.Image) -> np.ndarray:
        """Extract feature vector from a PIL image.

        Returns:
            np.ndarray of shape (512,) for Fashion-CLIP or (576,) fallback.
        """
        if image.mode != "RGB":
            image = image.convert("RGB")

        if self._backend == "fashion-clip":
            return self._extract_clip(image)
        else:
            return self._extract_mobilenet(image)

    def extract_from_bytes(self, image_bytes: bytes) -> np.ndarray:
        """Extract features from raw image bytes."""
        image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
        return self.extract(image)

    def extract_batch(self, images: list[Image.Image]) -> np.ndarray:
        """Extract features from a batch of PIL images (faster for CLIP)."""
        rgb_images = [
            img.convert("RGB") if img.mode != "RGB" else img
            for img in images
        ]
        if self._backend == "fashion-clip":
            return self._extract_clip_batch(rgb_images)
        else:
            return self._extract_mobilenet_batch(rgb_images)

    # ── Fashion-CLIP extraction ────────────────────────────────────────────────

    def _extract_clip(self, image: Image.Image) -> np.ndarray:
        inputs = self._clip_processor(
            images=image, return_tensors="pt"
        )
        inputs = {k: v.to(self.device) for k, v in inputs.items()}
        with torch.no_grad():
            feat = self._clip_model.get_image_features(**inputs)
            # L2-normalise — standard for CLIP (unit sphere, cosine-ready)
            feat = feat / feat.norm(dim=-1, keepdim=True)
        return feat.squeeze(0).cpu().numpy().astype(np.float32)

    def _extract_clip_batch(self, images: list[Image.Image]) -> np.ndarray:
        inputs = self._clip_processor(
            images=images, return_tensors="pt", padding=True
        )
        inputs = {k: v.to(self.device) for k, v in inputs.items()}
        with torch.no_grad():
            feat = self._clip_model.get_image_features(**inputs)
            feat = feat / feat.norm(dim=-1, keepdim=True)
        return feat.cpu().numpy().astype(np.float32)

    # ── MobileNetV3 fallback extraction ───────────────────────────────────────

    def _extract_mobilenet(self, image: Image.Image) -> np.ndarray:
        tensor = self._mobilenet_tf(image).unsqueeze(0).to(self.device)
        with torch.no_grad():
            feat = self._mobilenet(tensor)
        return feat.squeeze(0).cpu().numpy().astype(np.float32)

    def _extract_mobilenet_batch(self, images: list[Image.Image]) -> np.ndarray:
        tensors = [self._mobilenet_tf(img) for img in images]
        batch = torch.stack(tensors).to(self.device)
        with torch.no_grad():
            feat = self._mobilenet(batch)
        return feat.cpu().numpy().astype(np.float32)


# ── Global singleton (lazy loaded) ────────────────────────────────────────────
_extractor: ImageFeatureExtractor | None = None


def get_extractor() -> ImageFeatureExtractor:
    """Get (or create) the global feature extractor."""
    global _extractor
    if _extractor is None:
        _extractor = ImageFeatureExtractor()
    return _extractor


def get_embedding_dim() -> int:
    """Return the embedding dimension of the active extractor."""
    return get_extractor().embedding_dim


def extract_image_features(image: Image.Image) -> np.ndarray:
    """Convenience: extract features from a PIL image."""
    return get_extractor().extract(image)


def extract_bytes_features(image_bytes: bytes) -> np.ndarray:
    """Convenience: extract features from raw image bytes."""
    return get_extractor().extract_from_bytes(image_bytes)
