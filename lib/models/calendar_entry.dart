class CalendarEntry {
  int? id;
  late String uid;

  /// Hangi gün için planlandı
  late DateTime date;

  /// Kombin uid'si
  late String outfitUid;

  String? notes;
  late DateTime createdAt;

  CalendarEntry({
    this.id,
    required this.uid,
    required this.date,
    required this.outfitUid,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'date': date.toIso8601String(),
      'outfitUid': outfitUid,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CalendarEntry.fromMap(Map<String, dynamic> map) {
    return CalendarEntry(
      id: map['id'] as int?,
      uid: map['uid'] as String,
      date: DateTime.parse(map['date'] as String),
      outfitUid: map['outfitUid'] as String,
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
