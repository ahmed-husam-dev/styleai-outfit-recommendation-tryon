import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:styleai/core/constants/app_colors.dart';

/// Shared category → Color and category → IconData mappings.
/// Used by every screen that displays clothing items by category.
///
/// Canonical colors (approved):
///   Tops        — blue    #3B82F6
///   Bottoms     — brown   #795548
///   Jackets     — emerald #10B981
///   Dresses     — pink    #EC4899
///   Shoes       — slate   #546E7A
///   Accessories — amber   #F59E0B  (also covers subcategories:
///                                   Watch, Ring, Bracelet, Necklace,
///                                   Bag, Belt, Sunglasses, Hat, Scarf)
abstract final class CategoryStyle {
  // ── Helpers that resolve accessories to their subcategory ───
  /// Returns the display label for an item.
  /// Accessories show their subcategory (e.g. "Watch") instead of "Accessories".
  static String label(String category, String subcategory) {
    if (category == 'Accessories' && subcategory.isNotEmpty) return subcategory;
    return category;
  }

  /// Returns the color resolved to the subcategory for accessories.
  static Color colorOf(String category, [String subcategory = '']) {
    if (category == 'Accessories' && subcategory.isNotEmpty) return color(subcategory);
    return color(category);
  }

  /// Returns the icon resolved to the subcategory for accessories.
  static IconData iconOf(String category, [String subcategory = '']) {
    if (category == 'Accessories' && subcategory.isNotEmpty) return icon(subcategory);
    return icon(category);
  }
  // ── Colors ──────────────────────────────────────────────────
  static Color color(String category) {
    switch (category) {
      // Main categories
      case 'Tops':        return const Color(0xFF3B82F6);
      case 'Bottoms':     return const Color(0xFF795548);
      case 'Jackets':     return const Color(0xFF10B981);
      case 'Dresses':     return const Color(0xFFEC4899);
      case 'Shoes':       return const Color(0xFF546E7A);
      case 'Accessories': return const Color(0xFFF59E0B);
      // Accessory subcategories (API may send these as category)
      case 'Watch':
      case 'Ring':
      case 'Bracelet':
      case 'Necklace':
      case 'Bag':
      case 'Belt':
      case 'Sunglasses':
      case 'Hat':
      case 'Scarf':       return const Color(0xFFF59E0B);
      default:            return AppColors.primaryBlue;
    }
  }

  // ── Icons ───────────────────────────────────────────────────
  static IconData icon(String category) {
    switch (category) {
      // Main categories
      case 'Tops':        return FontAwesomeIcons.shirt;
      case 'Bottoms':     return FontAwesomeIcons.personWalking;
      case 'Jackets':     return Icons.dry_cleaning;
      case 'Dresses':     return Icons.style_outlined;
      case 'Shoes':       return FontAwesomeIcons.shoePrints;
      case 'Accessories': return Icons.watch_outlined;
      // Accessory subcategories
      case 'Watch':
      case 'Bracelet':    return Icons.watch_outlined;
      case 'Ring':        return Icons.circle_outlined;
      case 'Bag':         return Icons.shopping_bag_outlined;
      case 'Sunglasses':  return Icons.wb_sunny_outlined;
      case 'Necklace':
      case 'Belt':
      case 'Hat':
      case 'Scarf':       return Icons.watch_outlined;
      default:            return Icons.checkroom_outlined;
    }
  }
}
