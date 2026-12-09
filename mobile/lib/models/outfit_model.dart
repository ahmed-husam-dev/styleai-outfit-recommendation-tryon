/// StyleAI — Outfit Model
/// Represents a saved or AI-recommended outfit.
library;

class OutfitModel {
  const OutfitModel({
    required this.id,
    required this.name,
    required this.style,
    required this.itemIds,
    this.score          = 0,
    this.isSaved        = false,
    this.isFavorite     = false,
    this.eventId,
    this.sourceType     = OutfitSource.ai,
    this.createdAt,
  });

  final String       id;
  final String       name;
  final String       style;
  final List<String> itemIds;   // WardrobeItemModel ids
  final int          score;     // AI compatibility score 0–100
  final bool         isSaved;
  final bool         isFavorite;
  final String?      eventId;   // which event this was recommended for
  final OutfitSource sourceType; // ai or custom
  final DateTime?    createdAt;

  OutfitModel copyWith({
    String?       id,
    String?       name,
    String?       style,
    List<String>? itemIds,
    int?          score,
    bool?         isSaved,
    bool?         isFavorite,
    String?       eventId,
    OutfitSource? sourceType,
    DateTime?     createdAt,
  }) {
    return OutfitModel(
      id:         id         ?? this.id,
      name:       name       ?? this.name,
      style:      style      ?? this.style,
      itemIds:    itemIds    ?? this.itemIds,
      score:      score      ?? this.score,
      isSaved:    isSaved    ?? this.isSaved,
      isFavorite: isFavorite ?? this.isFavorite,
      eventId:    eventId    ?? this.eventId,
      sourceType: sourceType ?? this.sourceType,
      createdAt:  createdAt  ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id':         id,
        'name':       name,
        'style':      style,
        'itemIds':    itemIds,
        'score':      score,
        'isSaved':    isSaved,
        'isFavorite': isFavorite,
        'eventId':    eventId,
        'sourceType': sourceType.name,
        'createdAt':  createdAt?.toIso8601String(),
      };

  factory OutfitModel.fromMap(Map<String, dynamic> map) => OutfitModel(
        id:         map['id']         ?? '',
        name:       map['name']       ?? '',
        style:      map['style']      ?? '',
        itemIds:    List<String>.from(map['itemIds'] ?? []),
        score:      map['score']      ?? 0,
        isSaved:    map['isSaved']    ?? false,
        isFavorite: map['isFavorite'] ?? false,
        eventId:    map['eventId'],
        sourceType: OutfitSource.values.firstWhere(
          (e) => e.name == map['sourceType'],
          orElse: () => OutfitSource.ai,
        ),
        createdAt: map['createdAt'] != null
            ? DateTime.tryParse(map['createdAt'])
            : null,
      );

  @override
  String toString() =>
      'OutfitModel(id: $id, name: $name, score: $score)';
}

enum OutfitSource { ai, custom }