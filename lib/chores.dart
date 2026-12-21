import 'api.dart';

// Seçilebilen sıklıklar (gün).
const choreFrequencies = [1, 2, 3, 7, 14, 30];

String everyText(int days) => switch (days) {
  1 => 'Her gün',
  7 => 'Haftada bir',
  14 => '2 haftada bir',
  30 => 'Ayda bir',
  _ => '$days günde bir',
};

class Chore {
  Chore({
    required this.id,
    required this.title,
    required this.everyDays,
    required this.nextDue,
    required this.rotationIds,
    required this.rotation,
    required this.counts,
    required this.turnId,
    required this.isMyTurn,
    required this.lastDoneBy,
    required this.lastDoneAt,
    required this.canEdit,
  });

  factory Chore.fromJson(Map<String, dynamic> json) {
    final last = json['last_done_at'] as String?;
    return Chore(
      id: json['id'] as String,
      title: json['title'] as String,
      everyDays: json['every_days'] as int,
      nextDue: DateTime.parse(json['next_due'] as String),
      rotationIds: (json['rotation_ids'] as List<dynamic>).cast<String>(),
      rotation: (json['rotation'] as List<dynamic>).cast<String>(),
      counts: (json['counts'] as List<dynamic>).cast<int>(),
      turnId: json['turn_id'] as String? ?? '',
      isMyTurn: json['is_my_turn'] as bool? ?? false,
      lastDoneBy: json['last_done_by'] as String?,
      lastDoneAt: last == null ? null : DateTime.parse(last).toLocal(),
      canEdit: json['can_edit'] as bool,
    );
  }

  final String id;
  final String title;
  final int everyDays;
  final DateTime nextDue;
  final List<String> rotationIds;
  final List<String> rotation; // Sıradaki kişilerin adları.
  final List<int> counts; // Son 30 günde kaç kez yaptılar?
  final String turnId;
  final bool isMyTurn;
  final String? lastDoneBy;
  final DateTime? lastDoneAt;
  final bool canEdit; // Ekleyen ya da ev sahibiysen.

  String get turnName {
    final i = rotationIds.indexOf(turnId);
    return i < 0 ? '-' : rotation[i];
  }

  // "Ali 2 • Bea 1"
  String get countsText => [
    for (var i = 0; i < rotation.length; i++) '${rotation[i]} ${counts[i]}',
  ].join(' • ');

  // Günü gelmesine kaç gün var? Eksiyse gecikmiş.
  int get daysLeft {
    final now = DateTime.now();
    return DateTime.utc(
      nextDue.year,
      nextDue.month,
      nextDue.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }
}

extension ChoresApi on Api {
  Future<List<Chore>> chores(String homeId) async {
    final data = await send('GET', '/homes/$homeId/chores') as List<dynamic>;
    return [for (final c in data) Chore.fromJson(c as Map<String, dynamic>)];
  }

  // choreId verilirse o iş değiştirilir, yoksa yenisi eklenir.
  Future<void> saveChore(
    String homeId, {
    String? choreId,
    required String title,
    required int everyDays,
    required List<String> rotation,
    required DateTime nextDue,
  }) {
    final body = <String, Object>{
      'title': title,
      'every_days': everyDays,
      'rotation': rotation,
      'next_due': _isoDate(nextDue),
    };
    return choreId == null
        ? send('POST', '/homes/$homeId/chores', body)
        : send('PUT', '/homes/$homeId/chores/$choreId', body);
  }

  Future<void> deleteChore(String homeId, String choreId) =>
      send('DELETE', '/homes/$homeId/chores/$choreId');

  Future<void> doneChore(String homeId, String choreId) =>
      send('POST', '/homes/$homeId/chores/$choreId/done');
}

String _isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';