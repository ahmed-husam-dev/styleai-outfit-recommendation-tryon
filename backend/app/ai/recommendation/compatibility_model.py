"""StyleAI — Fashion Compatibility Model.

Two-level ML scoring with image feature support:

1. Pairwise Model (CompatibilityNet) — predicts if two items match
   - Input: Two item feature vectors concatenated
     * With images:    [576-dim emb_a | 576-dim emb_b]  = 1152-dim
     * Without images: [one-hot_a     | one-hot_b]       = ITEM_DIM*2
   - Output: Compatibility score (0-1)

2. Outfit-Level Model (OutfitNet) — predicts if a full outfit works
   - Input: mean-pooled + max-pooled item features
     * With images:    [576-dim mean | 576-dim max] = 1152-dim
     * Without images: [ITEM_DIM mean | ITEM_DIM max]
   - Output: Overall outfit quality score (0-1)

Combined ML Score = 0.8 * pairwise + 0.2 * outfit-level
"""

from __future__ import annotations

import os
import torch
import torch.nn as nn
import numpy as np

from app.ai.recommendation.fashion_data import ITEM_DIM, encode_item

# Image embedding dimension — Fashion-CLIP produces 512-dim
# (MobileNetV3 fallback produces 576-dim; dim is auto-detected from saved model)
IMAGE_EMBED_DIM = 512


# ──────────────────────────────────────────────────
# Model 1: Pairwise Compatibility
# ──────────────────────────────────────────────────

class CompatibilityNet(nn.Module):
    """Neural network for predicting item PAIR compatibility.

    Improvements over v1:
    - LeakyReLU(0.1) replaces ReLU  → eliminates dead neuron problem
    - LayerNorm replaces BatchNorm1d → stable for any batch size, better gradients
    - Residual connection on middle layer → stronger gradient flow

    Works with both one-hot (ITEM_DIM*2) and image (1024 / 1152) inputs.
    The input_dim is stored in the model so it can be reloaded correctly.
    """

    def __init__(self, input_dim: int = ITEM_DIM * 2):
        super().__init__()
        self.input_dim = input_dim

        hidden = max(256, input_dim // 4)
        mid    = hidden // 2

        # Input projection
        self.fc_in  = nn.Linear(input_dim, hidden)
        self.norm_in = nn.LayerNorm(hidden)

        # Middle block with residual
        self.fc_mid1  = nn.Linear(hidden, mid)
        self.norm_mid1 = nn.LayerNorm(mid)
        self.fc_mid2  = nn.Linear(mid, mid)
        self.norm_mid2 = nn.LayerNorm(mid)
        self.residual_proj = nn.Linear(hidden, mid)   # project residual to mid dim

        # Output head
        self.fc_out = nn.Sequential(
            nn.Linear(mid, 64),
            nn.LeakyReLU(0.1),
            nn.Linear(64, 1),
            nn.Sigmoid(),
        )

        self.act     = nn.LeakyReLU(0.1)
        self.drop_hi = nn.Dropout(0.3)
        self.drop_lo = nn.Dropout(0.2)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        # Input block
        h = self.act(self.norm_in(self.fc_in(x)))
        h = self.drop_hi(h)

        # Residual middle block
        res = self.residual_proj(h)
        h   = self.act(self.norm_mid1(self.fc_mid1(h)))
        h   = self.drop_lo(h)
        h   = self.act(self.norm_mid2(self.fc_mid2(h)) + res)

        return self.fc_out(h).squeeze(-1)


# ──────────────────────────────────────────────────
# Model 2: Outfit-Level Scoring
# ──────────────────────────────────────────────────

class OutfitNet(nn.Module):
    """Neural network for scoring a FULL outfit holistically.

    Input: mean-pooled + max-pooled item features (captures both
    average characteristics and standout features).

    Same architectural improvements as CompatibilityNet:
    LeakyReLU + LayerNorm + residual connection.
    """

    def __init__(self, input_dim: int = ITEM_DIM * 2):
        super().__init__()
        self.input_dim = input_dim

        hidden = max(256, input_dim // 4)
        mid    = hidden // 2

        self.fc_in   = nn.Linear(input_dim, hidden)
        self.norm_in = nn.LayerNorm(hidden)

        self.fc_mid1   = nn.Linear(hidden, mid)
        self.norm_mid1 = nn.LayerNorm(mid)
        self.fc_mid2   = nn.Linear(mid, mid)
        self.norm_mid2 = nn.LayerNorm(mid)
        self.residual_proj = nn.Linear(hidden, mid)

        self.fc_out = nn.Sequential(
            nn.Linear(mid, 64),
            nn.LeakyReLU(0.1),
            nn.Linear(64, 1),
            nn.Sigmoid(),
        )

        self.act     = nn.LeakyReLU(0.1)
        self.drop_hi = nn.Dropout(0.3)
        self.drop_lo = nn.Dropout(0.2)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        h   = self.act(self.norm_in(self.fc_in(x)))
        h   = self.drop_hi(h)
        res = self.residual_proj(h)
        h   = self.act(self.norm_mid1(self.fc_mid1(h)))
        h   = self.drop_lo(h)
        h   = self.act(self.norm_mid2(self.fc_mid2(h)) + res)
        return self.fc_out(h).squeeze(-1)


# ──────────────────────────────────────────────────
# Model 3: OutfitTransformer (v3 — replaces MLP pair)
# ──────────────────────────────────────────────────

class OutfitTransformer(nn.Module):
    """Transformer-based outfit compatibility scorer.

    Replaces the dual MLP approach (CompatibilityNet + OutfitNet) with
    a single model that uses self-attention across ALL outfit items.

    Why better than MLP:
    - Attention sees every item in context of every other item
    - Learns "shoes matter more when the jacket is formal"
    - One model handles both pairwise (2 items) and full outfit (3-8 items)
    - GELU + LayerNorm + Pre-LN = zero dead neurons by design

    Architecture:
        [CLS, item1, item2, ..., itemN]
              ↓  TransformerEncoder  (3 layers, 8 heads, Pre-LayerNorm)
         CLS output  →  MLP head  →  Sigmoid  →  score in [0, 1]

    Args:
        embed_dim:  Item embedding dimension (512 for Fashion-CLIP,
                    576 for MobileNetV3 fallback, auto-detected at load time).
        d_model:    Transformer hidden dimension (256).
        num_heads:  Attention heads (8).  d_model must be divisible by num_heads.
        num_layers: Transformer layers (3).
        dropout:    Dropout rate (0.1).
        max_items:  Maximum items in an outfit, excluding CLS (8).
    """

    def __init__(
        self,
        embed_dim: int = IMAGE_EMBED_DIM,
        d_model: int = 256,
        num_heads: int = 8,
        num_layers: int = 3,
        dropout: float = 0.1,
        max_items: int = 8,
    ):
        super().__init__()
        self.embed_dim = embed_dim
        self.d_model   = d_model
        self.max_items = max_items

        # Project item embeddings to model dim
        self.item_proj = nn.Sequential(
            nn.Linear(embed_dim, d_model),
            nn.LayerNorm(d_model),
        )

        # Learnable CLS token (small initialisation for stability)
        self.cls_token = nn.Parameter(torch.randn(1, 1, d_model) * 0.02)

        # Positional embeddings: 0 = CLS, 1..max_items = item slots
        self.pos_embedding = nn.Embedding(max_items + 1, d_model)

        # Transformer encoder — Pre-LayerNorm (norm_first=True) for stable training
        encoder_layer = nn.TransformerEncoderLayer(
            d_model=d_model,
            nhead=num_heads,
            dim_feedforward=d_model * 4,
            dropout=dropout,
            activation="gelu",      # GELU: smooth, no dead neurons
            batch_first=True,
            norm_first=True,        # Pre-LN: more stable than Post-LN
        )
        self.transformer = nn.TransformerEncoder(
            encoder_layer,
            num_layers=num_layers,
            norm=nn.LayerNorm(d_model),
        )

        # Output head: CLS token → score
        self.head = nn.Sequential(
            nn.LayerNorm(d_model),
            nn.Linear(d_model, 64),
            nn.GELU(),
            nn.Dropout(dropout),
            nn.Linear(64, 1),
            nn.Sigmoid(),
        )

        self._init_weights()

    def _init_weights(self):
        for m in self.modules():
            if isinstance(m, nn.Linear):
                nn.init.xavier_uniform_(m.weight)
                if m.bias is not None:
                    nn.init.zeros_(m.bias)

    def forward(
        self,
        item_embeds: torch.Tensor,
        padding_mask: torch.Tensor | None = None,
    ) -> torch.Tensor:
        """Score an outfit from a batch of item embedding sequences.

        Args:
            item_embeds:  (B, S, embed_dim) item feature vectors.
            padding_mask: (B, S) bool tensor — True marks PAD positions.

        Returns:
            (B,) compatibility scores in [0, 1].
        """
        B, S, _ = item_embeds.shape

        # 1. Project items
        x = self.item_proj(item_embeds)                              # (B, S, d_model)

        # 2. Add positional embeddings (items start at position 1)
        pos = torch.arange(1, S + 1, device=x.device).unsqueeze(0)  # (1, S)
        x   = x + self.pos_embedding(pos)

        # 3. Prepend CLS token (position 0)
        cls     = self.cls_token.expand(B, -1, -1)                   # (B, 1, d_model)
        cls_pos = torch.zeros(B, 1, dtype=torch.long, device=x.device)
        cls     = cls + self.pos_embedding(cls_pos)
        x       = torch.cat([cls, x], dim=1)                         # (B, S+1, d_model)

        # 4. Extend padding mask — CLS is never masked
        if padding_mask is not None:
            cls_false = torch.zeros(B, 1, dtype=torch.bool, device=x.device)
            full_mask = torch.cat([cls_false, padding_mask], dim=1)  # (B, S+1)
        else:
            full_mask = None

        # 5. Transformer
        out = self.transformer(x, src_key_padding_mask=full_mask)    # (B, S+1, d_model)

        # 6. CLS token → score
        return self.head(out[:, 0, :]).squeeze(-1)                   # (B,)


# ──────────────────────────────────────────────────
# Predictor Wrapper
# ──────────────────────────────────────────────────

class CompatibilityPredictor:
    """High-level wrapper combining pairwise + outfit-level models.

    Automatically detects whether models were trained with image features
    (1152-dim) or one-hot encoding (ITEM_DIM*2) and uses the correct
    encoding at inference time.
    """

    def __init__(self, model_path: str | None = None):
        self.device = torch.device("cpu")
        self._pair_loaded   = False
        self._outfit_loaded = False
        self._transformer_loaded = False
        self._uses_image_features = False

        # Default dims (overridden by saved model)
        pair_input_dim   = ITEM_DIM * 2
        outfit_input_dim = ITEM_DIM * 2

        if model_path and os.path.exists(model_path):
            state = torch.load(model_path, map_location=self.device,
                               weights_only=False)

            if "transformer" in state:
                # ── v3: OutfitTransformer format ──
                t_state   = state["transformer"]
                config    = state.get("config", {})
                embed_dim = config.get("embed_dim") or t_state["item_proj.0.weight"].shape[1]
                d_model   = config.get("d_model") or t_state["item_proj.0.weight"].shape[0]
                num_heads = config.get("num_heads", 8)
                # Detect num_layers from config or state keys
                num_layers = config.get("num_layers") or sum(
                    1 for k in t_state
                    if k.startswith("transformer.layers.") and k.endswith(".norm1.weight")
                )
                self._transformer = OutfitTransformer(
                    embed_dim=embed_dim,
                    d_model=d_model,
                    num_heads=num_heads,
                    num_layers=max(num_layers, 1),
                ).to(self.device)
                self._transformer.load_state_dict(t_state)
                self._transformer.eval()
                self._transformer_loaded  = True
                self._pair_loaded         = True   # transformer handles pairwise too
                self._outfit_loaded       = True
                self._uses_image_features = (embed_dim == IMAGE_EMBED_DIM or embed_dim == 576)
                print(f"  [INIT] OutfitTransformer loaded "
                      f"(embed={embed_dim}, d_model={d_model}, "
                      f"heads={num_heads}, layers={num_layers}): {model_path}")

            elif "pair_model" in state:
                # ── v2: dual MLP format ──
                pair_state   = state["pair_model"]
                outfit_state = state.get("outfit_model")
                pair_input_dim = pair_state["fc_in.weight"].shape[1] \
                    if "fc_in.weight" in pair_state \
                    else pair_state.get("net.0.weight", torch.zeros(1, ITEM_DIM * 2)).shape[1]
                self._uses_image_features = (pair_input_dim == IMAGE_EMBED_DIM * 2
                                             or pair_input_dim == 576 * 2)
                try:
                    self.pair_model = CompatibilityNet(pair_input_dim).to(self.device)
                    self.pair_model.load_state_dict(pair_state, strict=False)
                    self._pair_loaded = True
                except Exception:
                    self.pair_model = CompatibilityNet(pair_input_dim).to(self.device)

                if outfit_state is not None:
                    try:
                        outfit_input_dim = outfit_state["fc_in.weight"].shape[1] \
                            if "fc_in.weight" in outfit_state \
                            else outfit_state.get("net.0.weight", torch.zeros(1, ITEM_DIM * 2)).shape[1]
                        self.outfit_model = OutfitNet(outfit_input_dim).to(self.device)
                        self.outfit_model.load_state_dict(outfit_state, strict=False)
                        self._outfit_loaded = True
                    except Exception:
                        self.outfit_model = OutfitNet(outfit_input_dim).to(self.device)
                else:
                    self.outfit_model = OutfitNet(outfit_input_dim).to(self.device)

                mode = "image" if self._uses_image_features else "one-hot"
                print(f"  [INIT] Compatibility MLPs loaded ({mode}, "
                      f"pair={pair_input_dim}-dim): {model_path}")
                if self._pair_loaded:
                    self.pair_model.eval()
                if self._outfit_loaded:
                    self.outfit_model.eval()

            else:
                # ── v1: legacy single-model format ──
                try:
                    pair_input_dim = state["net.0.weight"].shape[1]
                    self.pair_model = CompatibilityNet(pair_input_dim).to(self.device)
                    self.pair_model.load_state_dict(state, strict=False)
                    self.outfit_model = OutfitNet(pair_input_dim).to(self.device)
                    self._pair_loaded = True
                    self._uses_image_features = (pair_input_dim == IMAGE_EMBED_DIM * 2)
                    self.pair_model.eval()
                    print(f"  [INIT] Pairwise model loaded (legacy): {model_path}")
                except Exception:
                    print(f"  [INIT] Could not load model: {model_path}")

        else:
            # No model file — unscored fallback
            self.pair_model  = CompatibilityNet(pair_input_dim).to(self.device)
            self.outfit_model = OutfitNet(outfit_input_dim).to(self.device)
            print("  [INIT] Compatibility model: not trained yet")

    @property
    def is_loaded(self) -> bool:
        return self._pair_loaded or self._transformer_loaded

    @property
    def has_outfit_model(self) -> bool:
        return self._outfit_loaded or self._transformer_loaded

    @property
    def uses_image_features(self) -> bool:
        return self._uses_image_features

    @property
    def is_transformer(self) -> bool:
        return self._transformer_loaded

    def _get_item_vector(self, item: dict) -> np.ndarray:
        """Get the feature vector for an item.

        If the model uses image features AND the item has an embedding,
        returns the image embedding. Otherwise falls back to one-hot.
        """
        if self._uses_image_features:
            # Use pre-computed image embedding if available
            emb = item.get("image_embedding")
            if emb is not None:
                if isinstance(emb, list):
                    emb = np.array(emb, dtype=np.float32)
                return emb.astype(np.float32)

            # Try extracting from image_url/image bytes if available
            image_bytes = item.get("image_bytes")
            if image_bytes is not None:
                try:
                    from app.ai.recommendation.image_features import extract_bytes_features
                    return extract_bytes_features(image_bytes)
                except Exception:
                    pass

            # Fallback: zero vector (neutral) — one-hot would be wrong dim
            # Use actual extractor dim in case fallback backend (576) is active
            try:
                from app.ai.recommendation.image_features import get_embedding_dim
                dim = get_embedding_dim()
            except Exception:
                dim = IMAGE_EMBED_DIM
            return np.zeros(dim, dtype=np.float32)

        # One-hot encoding (original approach)
        return encode_item(item)

    def _predict_with_transformer(self, outfit_items: list[dict]) -> float:
        """Score outfit using OutfitTransformer (attention over all items)."""
        vecs = [self._get_item_vector(item) for item in outfit_items]
        embed_dim  = len(vecs[0])
        max_items  = self._transformer.max_items
        seq_len    = min(len(vecs), max_items)

        padded = np.zeros((1, max_items, embed_dim), dtype=np.float32)
        mask   = np.ones((1, max_items),             dtype=bool)   # True = PAD

        for i, v in enumerate(vecs[:seq_len]):
            padded[0, i] = v
            mask[0, i]   = False   # real item

        t_embeds = torch.tensor(padded, dtype=torch.float32).to(self.device)
        t_mask   = torch.tensor(mask,   dtype=torch.bool).to(self.device)

        with torch.no_grad():
            score = self._transformer(t_embeds, t_mask).item()

        return score

    def predict_pair(self, item_a: dict, item_b: dict) -> float:
        """Predict compatibility between two items (0.0 – 1.0)."""
        if self._transformer_loaded:
            return self._predict_with_transformer([item_a, item_b])

        if not self._pair_loaded:
            return 0.5

        vec_a    = self._get_item_vector(item_a)
        vec_b    = self._get_item_vector(item_b)
        combined = np.concatenate([vec_a, vec_b])
        tensor   = torch.tensor(combined, dtype=torch.float32).unsqueeze(0).to(self.device)

        with torch.no_grad():
            score = self.pair_model(tensor).item()

        return score

    def predict_outfit_pairwise(self, outfit_items: list[dict]) -> float:
        """Predict outfit compatibility via pairwise averaging (MLP fallback)."""
        if self._transformer_loaded:
            return self._predict_with_transformer(outfit_items)

        if not self._pair_loaded or len(outfit_items) < 2:
            return 0.5

        total = 0.0
        pairs = 0
        for i in range(len(outfit_items)):
            for j in range(i + 1, len(outfit_items)):
                total += self.predict_pair(outfit_items[i], outfit_items[j])
                pairs += 1

        return total / pairs if pairs > 0 else 0.5

    def predict_outfit_holistic(self, outfit_items: list[dict]) -> float:
        """Predict outfit quality holistically (MLP fallback)."""
        if self._transformer_loaded:
            return self._predict_with_transformer(outfit_items)

        if not self._outfit_loaded or len(outfit_items) < 2:
            return 0.5

        vectors  = [self._get_item_vector(item) for item in outfit_items]
        stacked  = np.stack(vectors)
        combined = np.concatenate([stacked.mean(axis=0), stacked.max(axis=0)])
        tensor   = torch.tensor(combined, dtype=torch.float32).unsqueeze(0).to(self.device)

        with torch.no_grad():
            score = self.outfit_model(tensor).item()

        return score

    def predict_outfit(self, outfit_items: list[dict]) -> float:
        """Score a full outfit.

        OutfitTransformer (v3): single forward pass over all items.
        MLP fallback (v2):      80% pairwise + 20% holistic.
        """
        if self._transformer_loaded:
            return self._predict_with_transformer(outfit_items)

        pairwise = self.predict_outfit_pairwise(outfit_items)
        if self._outfit_loaded:
            holistic = self.predict_outfit_holistic(outfit_items)
            return 0.8 * pairwise + 0.2 * holistic
        return pairwise
