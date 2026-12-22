import 'api.dart';

class Note {
  Note({
    required this.id,
    required this.title,
    required this.body,
    required this.updatedBy,
    required this.updatedAt,
    required this.visibleTo,
    required this.visibleNames,
  });

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    updatedBy: json['updated_by'] as String,
    updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
    visibleTo: (json['visible_to'] as List<dynamic>).cast<String>(),
    visibleNames: (json['visible_names'] as List<dynamic>).cast<String>(),
  );

  final String id;
  final String title;
  final String body;
  final String updatedBy; // Son düzenleyenin adı.
  final DateTime updatedAt;
  final List<String> visibleTo; // Boşsa evdeki herkes.
  final List<String> visibleNames;

  bool get isPrivate => visibleTo.isNotEmpty;
}

extension NotesApi on Api {
  Future<List<Note>> notes(String homeId) async {
    final data = await send('GET', '/homes/$homeId/notes') as List<dynamic>;
    return [for (final n in data) Note.fromJson(n as Map<String, dynamic>)];
  }

  // noteId verilirse o not değiştirilir, yoksa yenisi eklenir.
  Future<void> saveNote(
    String homeId, {
    String? noteId,
    required String title,
    required String body,
    required List<String> visibleTo, // Boşsa evdeki herkes.
  }) {
    final data = <String, Object>{
      'title': title,
      'body': body,
      'visible_to': visibleTo,
    };
    return noteId == null
        ? send('POST', '/homes/$homeId/notes', data)
        : send('PUT', '/homes/$homeId/notes/$noteId', data);
  }

  Future<void> deleteNote(String homeId, String noteId) =>
      send('DELETE', '/homes/$homeId/notes/$noteId');
}