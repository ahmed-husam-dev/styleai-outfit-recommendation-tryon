"""StyleAI — Image Preprocessing Pipeline.

Prepares clothing images for the recognition model:
1. Background removal (optional)
2. Resize to model input size
3. Normalize pixel values
4. Convert to tensor format
"""

import io
import torch
import numpy as np
from PIL import Image
from torchvision import transforms


# Standard ImageNet normalization (used by MobileNet/EfficientNet)
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]

# Model input size
INPUT_SIZE = (224, 224)


def get_transform() -> transforms.Compose:
    """Get inference image transform pipeline."""
    return transforms.Compose([
        transforms.Resize(INPUT_SIZE),
        transforms.ToTensor(),
        transforms.Normalize(mean=IMAGENET_MEAN, std=IMAGENET_STD),
    ])


def preprocess_image(image_bytes: bytes, remove_bg: bool = True) -> torch.Tensor:
    """Full preprocessing pipeline for a clothing image.

    Args:
        image_bytes: Raw image bytes from upload.
        remove_bg: Whether to remove background first.

    Returns:
        Preprocessed tensor ready for model input [1, 3, 224, 224].
    """
    # Optional background removal
    if remove_bg:
        try:
            from rembg import remove
            image_bytes = remove(image_bytes)
        except ImportError:
            pass  # Skip if rembg not installed

    # Load image — paste onto white background if transparent
    # (rembg produces RGBA with transparent bg, which becomes black in RGB)
    raw_image = Image.open(io.BytesIO(image_bytes))
    if raw_image.mode == "RGBA":
        white_bg = Image.new("RGB", raw_image.size, (255, 255, 255))
        white_bg.paste(raw_image, mask=raw_image.split()[3])
        image = white_bg
    else:
        image = raw_image.convert("RGB")

    # Apply transforms
    transform = get_transform()
    tensor = transform(image)

    # Add batch dimension
    return tensor.unsqueeze(0)


def preprocess_for_color(image_bytes: bytes) -> Image.Image:
    """Preprocess image specifically for color detection.

    Returns PIL Image with background removed (if possible).
    """
    try:
        from rembg import remove
        clean_bytes = remove(image_bytes)
        raw_image = Image.open(io.BytesIO(clean_bytes))
        if raw_image.mode == "RGBA":
            # Use white background so dark clothing colors aren't polluted
            white_bg = Image.new("RGB", raw_image.size, (255, 255, 255))
            white_bg.paste(raw_image, mask=raw_image.split()[3])
            return white_bg
        return raw_image.convert("RGB")
    except ImportError:
        raw_image = Image.open(io.BytesIO(image_bytes))
        if raw_image.mode == "RGBA":
            # Handle transparency — paste onto white background
            white_bg = Image.new("RGB", raw_image.size, (255, 255, 255))
            white_bg.paste(raw_image, mask=raw_image.split()[3])
            return white_bg
        return raw_image.convert("RGB")
