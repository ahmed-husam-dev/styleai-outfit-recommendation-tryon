/// StyleAI — Wardrobe Item Model
/// Represents a single clothing item in the user's digital wardrobe.
library;

import 'package:flutter/material.dart';

class WardrobeItemModel {
  const WardrobeItemModel({
    required this.id,
    required this.name,
    required this.category,
    this.subcategory  = '',
    this.color        = '',
    this.colorRgb,
    this.style        = '',
    this.description  = '',
    this.imageUrl     = '',
    this.imagePath    = '',
    this.createdAt,
  });

  final String    id;
  final String    name;
  final String    category;    // Tops / Bottoms / Dresses / Shoes / Jackets / Accessories
  final String    subcategory; // e.g. T-Shirt, Jeans, Sneakers, Blazer …
  final String    color;       // Named color — fallback display only
  final List<int>? colorRgb;  // [R, G, B] — primary color representation
  final String    style;
  final String    description; // Auto-generated template description
  final String    imageUrl;    // remote URL (after backend upload)
  final String    imagePath;   // local path (before upload)
  final DateTime? createdAt;

  /// Returns the item color as a Flutter Color from RGB values.
  /// Falls back to grey if RGB is not available.
  Color get displayColor {
    if (colorRgb != null && colorRgb!.length == 3) {
      return Color.fromRGBO(colorRgb![0], colorRgb![1], colorRgb![2], 1.0);
    }
    return Colors.grey;
  }

  /// Whether this item has a detected RGB color value.
  bool get hasColorRgb => colorRgb != null && colorRgb!.length == 3;

  WardrobeItemModel copyWith({
    String?    id,
    String?    name,
    String?    category,
    String?    subcategory,
    String?    color,
    List<int>? colorRgb,
    String?    style,
    String?    description,
    String?    imageUrl,
    String?    imagePath,
    DateTime?  createdAt,
  }) {
    return WardrobeItemModel(
      id:          id          ?? this.id,
      name:        name        ?? this.name,
      category:    category    ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      color:       color       ?? this.color,
      colorRgb:    colorRgb    ?? this.colorRgb,
      style:       style       ?? this.style,
      description: description ?? this.description,
      imageUrl:    imageUrl    ?? this.imageUrl,
      imagePath:   imagePath   ?? this.imagePath,
      createdAt:   createdAt   ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id':          id,
        'name':        name,
        'category':    category,
        'subcategory': subcategory,
        'color':       color,
        'color_rgb':   colorRgb,
        'style':       style,
        'description': description,
        'imageUrl':    imageUrl,
        'imagePath':   imagePath,
        'createdAt':   createdAt?.toIso8601String(),
      };

  factory WardrobeItemModel.fromMap(Map<String, dynamic> map) {
    List<int>? rgb;
    final rawRgb = map['color_rgb'];
    if (rawRgb is List && rawRgb.length == 3) {
      rgb = [rawRgb[0] as int, rawRgb[1] as int, rawRgb[2] as int];
    }

    return WardrobeItemModel(
      id:          map['id']          ?? '',
      name:        map['name']        ?? '',
      category:    map['category']    ?? '',
      subcategory: map['subcategory'] ?? '',
      color:       map['color']       ?? '',
      colorRgb:    rgb,
      style:       map['style']       ?? '',
      description: map['description'] ?? '',
      imageUrl:    map['imageUrl']    ?? map['image_url'] ?? '',
      imagePath:   map['imagePath']   ?? '',
      createdAt:   map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'])
          : null,
    );
  }

  @override
  String toString() =>
      'WardrobeItemModel(id: $id, name: $name, category: $category)';
}
