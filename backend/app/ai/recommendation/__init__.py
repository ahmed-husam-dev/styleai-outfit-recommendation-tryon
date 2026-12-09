"""StyleAI — Outfit Recommendation Engine (v2).

Hybrid ML + rule-based + preference system that generates outfit
recommendations using a 40/40/20 scoring formula with body profile
adjustments and diversity-aware ranking.

Modules:
    color_harmony        — Color matching rules (75+ named colors)
    outfit_generator     — Valid outfit combination generator
    scoring              — Multi-dimensional outfit scoring (0-100)
    trends               — Configurable fashion trend scoring (JSON-based)
    seasonal             — Seasonal awareness scoring
    compatibility_model  — Neural network (pairwise + outfit-level)
    outfit_filter        — Pre-filter bad combos before scoring
    body_profile         — Body shape / skin tone / height adjustments
    user_preferences     — User preferences + feedback learning
    diversity            — Diversity-aware re-ranking
    essentials           — Wardrobe essentials checklist (research-backed)
    polyvore_mapper      — Polyvore dataset category mapping
    fashion_data         — Item encoding and training data
    engine               — Main entry point for recommendations
"""

from app.ai.recommendation.engine import recommend
from app.ai.recommendation.essentials import check_essentials
from app.ai.recommendation.user_preferences import record_feedback

__all__ = ["recommend", "check_essentials", "record_feedback"]
