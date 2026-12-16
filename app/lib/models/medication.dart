/// One medicine reminder. Times are minutes after midnight (08:30 = 510).
/// Shared by the elder phone and paired family (docs/DECISIONS.md D36).
class Medication {
  final String id, name, dose, note;
  final List<int> times;

  /// Milliseconds since epoch of the last edit. Doses whose time is before this
  /// moment are never reported as missed (a medicine added at 9 PM with an 8 AM
  /// time must not alarm family).
  final int updatedAt;
  const Medication({
    required this.id,
    required this.name,
    this.dose = '',
    this.note = '',
    this.times = const [],
    this.updatedAt = 0,
  });

  Medication copyWith({String? name, String? dose, String? note, List<int>? times, int? updatedAt}) =>
      Medication(
        id: id,
        name: name ?? this.name,
        dose: dose ?? this.dose,
        note: note ?? this.note,
        times: times ?? this.times,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toMap() =>
      {'id': id, 'name': name, 'dose': dose, 'note': note, 'times': times, 'updatedAt': updatedAt};

  static Medication? fromMap(Object? o) {
    if (o is! Map) return null;
    final name = '${o['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    final times = <int>[
      for (final t in (o['times'] as List? ?? const []))
        if (t is num && t >= 0 && t < 1440) t.toInt(),
    ]..sort();
    return Medication(
      id: '${o['id'] ?? DateTime.now().microsecondsSinceEpoch}',
      name: name,
      dose: '${o['dose'] ?? ''}',
      note: '${o['note'] ?? ''}',
      times: times,
      updatedAt: (o['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }

  static String timeText(int minutes) {
    final h = minutes ~/ 60, m = minutes % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
  }
}

/// The next dose across all medicines, for the summary line.
({Medication med, DateTime at})? nextDose(List<Medication> meds, DateTime now) {
  ({Medication med, DateTime at})? best;
  for (final med in meds) {
    for (final t in med.times) {
      var at = DateTime(now.year, now.month, now.day, t ~/ 60, t % 60);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      if (best == null || at.isBefore(best.at)) best = (med: med, at: at);
    }
  }
  return best;
}
