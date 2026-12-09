"""StyleAI — Template-Based Clothing Description Generator.

Generates a natural language description for a clothing item
using its detected attributes — no external API required.

Examples:
  "A casual plain navy blue men's T-shirt"
  "A formal striped white women's blouse"
  "A sporty dark green men's running shoes"
  "A casual patterned black women's maxi dress"
"""


# Article selection helper
def _article(word: str) -> str:
    """Returns 'an' if word starts with a vowel sound, else 'a'."""
    return "an" if word and word[0].lower() in "aeiou" else "a"


def generate_description(
    category: str,
    color: str,
    style: str = "",
    subcategory: str = "",
    gender: str = "",
) -> str:
    """Build a natural language description from clothing attributes.

    Args:
        category:    Main category  (e.g. "Tops", "Shoes")
        color:       Named color    (e.g. "Navy Blue", "White")
        style:       Style tag      (e.g. "Casual", "Formal", "Sporty")
        subcategory: Sub-type       (e.g. "T-Shirt", "Football Boots")
        gender:      "Male"/"Female" or "men"/"women" (optional)

    Returns:
        A natural sentence like "A casual navy blue men's T-shirt"
    """
    parts = []

    # 1. Style  (e.g. "casual")
    if style:
        parts.append(style.lower())

    # 2. Color  (e.g. "navy blue")
    if color:
        parts.append(color.lower())

    # 3. Gender possessive (e.g. "men's" / "women's")
    g = gender.lower() if gender else ""
    if g in ("male", "men", "m"):
        parts.append("men's")
    elif g in ("female", "women", "f"):
        parts.append("women's")

    # 4. Item label — prefer subcategory, fall back to category
    label = subcategory if subcategory else _category_label(category)
    parts.append(label.lower())

    # Join and capitalise first letter
    description_body = " ".join(parts)
    article = _article(description_body)
    return f"{article.capitalize()} {description_body}"


def _category_label(category: str) -> str:
    """Return a readable singular label for a main category."""
    labels = {
        "Tops":        "top",
        "Bottoms":     "bottom",
        "Dresses":     "dress",
        "Shoes":       "shoes",
        "Jackets":     "jacket",
        "Accessories": "accessory",
    }
    return labels.get(category, category.lower())
