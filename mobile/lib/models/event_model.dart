/// StyleAI — Event Model
/// Represents a user-created calendar event with outfit context.
library;

class EventModel {
  const EventModel({
    required this.id,
    required this.title,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.formality            = 'Casual',
    this.activityLevel        = 'Low',
    this.environment          = 'Indoor',
    this.dressCode            = '',
    this.recommendedOutfitId,
    this.confirmedOutfitIds   = const [],
    this.confirmedOutfitScore,
  });

  final String       id;
  final String       title;
  final DateTime     date;
  final String       startTime;             // e.g. "09:00"
  final String       endTime;               // e.g. "10:00"
  final String       formality;             // Casual / Formal / Sporty / …
  final String       activityLevel;         // Low / Medium / High
  final String       environment;           // Indoor / Outdoor / Both
  final String       dressCode;             // optional (legacy)
  final String?      recommendedOutfitId;   // set after AI recommendation
  /// Item IDs of the outfit the user confirmed wearing to this event.
  /// Persisted to Firestore so the confirmed state survives app restarts.
  final List<String> confirmedOutfitIds;
  /// AI score (0-100) of the confirmed outfit.
  /// Persisted so the Edit Event screen can show it even for past events
  /// whose candidates are no longer in memory.
  final double?      confirmedOutfitScore;

  /// Returns true if event is today
  bool get isToday {
    final now = DateTime.now();
    return date.year  == now.year &&
           date.month == now.month &&
           date.day   == now.day;
  }

  /// Formatted date string e.g. "Feb 20, 2026"
  String get formattedDate {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Formatted time range e.g. "09:00 - 10:00"
  String get timeRange => '$startTime - $endTime';

  EventModel copyWith({
    String?       id,
    String?       title,
    DateTime?     date,
    String?       startTime,
    String?       endTime,
    String?       formality,
    String?       activityLevel,
    String?       environment,
    String?       dressCode,
    String?       recommendedOutfitId,
    List<String>? confirmedOutfitIds,
    // Use Object? sentinel so callers can explicitly pass null to clear the score
    Object?       confirmedOutfitScore = _sentinel,
  }) {
    return EventModel(
      id:                   id                  ?? this.id,
      title:                title               ?? this.title,
      date:                 date                ?? this.date,
      startTime:            startTime           ?? this.startTime,
      endTime:              endTime             ?? this.endTime,
      formality:            formality           ?? this.formality,
      activityLevel:        activityLevel       ?? this.activityLevel,
      environment:          environment         ?? this.environment,
      dressCode:            dressCode           ?? this.dressCode,
      recommendedOutfitId:  recommendedOutfitId ?? this.recommendedOutfitId,
      confirmedOutfitIds:   confirmedOutfitIds  ?? this.confirmedOutfitIds,
      confirmedOutfitScore: confirmedOutfitScore == _sentinel
          ? this.confirmedOutfitScore
          : confirmedOutfitScore as double?,
    );
  }

  static const Object _sentinel = Object();

  /// Firestore / local storage — camelCase keys
  Map<String, dynamic> toMap() => {
        'id':                   id,
        'title':                title,
        'date':                 date.toIso8601String(),
        'startTime':            startTime,
        'endTime':              endTime,
        'formality':            formality,
        'activityLevel':        activityLevel,
        'environment':          environment,
        'dressCode':            dressCode,
        'recommendedOutfitId':  recommendedOutfitId,
        'confirmedOutfitIds':   confirmedOutfitIds,
        'confirmedOutfitScore': confirmedOutfitScore,
      };

  /// Backend API payload — snake_case keys expected by FastAPI.
  Map<String, dynamic> toApiMap() => {
        'title':          title,
        'date':           date.toIso8601String(),
        'start_time':     startTime,
        'end_time':       endTime,
        'formality':      formality,
        'activity_level': activityLevel,
        'environment':    environment,
        'dress_code':     dressCode,
      };

  /// Recommendation engine event dict — includes id + title for event assignment key.
  /// Also includes confirmed_outfit_ids so the engine can exempt the already-
  /// confirmed outfit from the 7-day worn exclusion (keeps it in the candidate
  /// list after app restart so the user can still see and navigate to it).
  Map<String, dynamic> toRecommendMap() => {
        'id':                   id,
        'title':                title,
        'date':                 date.toIso8601String(),
        'start_time':           startTime,
        'end_time':             endTime,
        'formality':            formality,
        'activity_level':       activityLevel,
        'environment':          environment,
        'dress_code':           dressCode,
        'confirmed_outfit_ids': confirmedOutfitIds,
      };

  /// Handles both camelCase (Firestore/local) and snake_case (backend API response).
  factory EventModel.fromMap(Map<String, dynamic> map) => EventModel(
        id:            map['id']            ?? '',
        title:         map['title']         ?? '',
        date:          DateTime.parse(map['date'] as String),
        startTime:     map['startTime']     ?? map['start_time']     ?? '',
        endTime:       map['endTime']       ?? map['end_time']       ?? '',
        formality:     map['formality']     ?? 'Casual',
        activityLevel: map['activityLevel'] ?? map['activity_level'] ?? 'Low',
        environment:   map['environment']   ?? 'Indoor',
        dressCode:     map['dressCode']     ?? map['dress_code']     ?? '',
        recommendedOutfitId:
            map['recommendedOutfitId'] ?? map['recommended_outfit_id'],
        confirmedOutfitIds: _parseStringList(
            map['confirmedOutfitIds'] ?? map['confirmed_outfit_ids']),
        confirmedOutfitScore: (map['confirmedOutfitScore']
                ?? map['confirmed_outfit_score'] as num?)
            ?.toDouble(),
      );

  static List<String> _parseStringList(dynamic raw) {
    if (raw == null) return const [];
    if (raw is List) return raw.cast<String>();
    return const [];
  }

  @override
  String toString() =>
      'EventModel(id: $id, title: $title, date: $formattedDate)';
}