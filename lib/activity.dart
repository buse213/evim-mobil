import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'receipts.dart' show formatDate;

class Activity {
  Activity({
    required this.id,
    required this.kind,
    required this.userName,
    required this.text,
    required this.at,
  });

  factory Activity.fromJson(Map<String, dynamic> json) => Activity(
    id: json['id'] as int,
    kind: json['kind'] as String,
    userName: json['user_name'] as String,
    text: json['text'] as String,
    at: DateTime.parse(json['at'] as String).toLocal(),
  );

  final int id;
  final String kind;
  final String userName;
  final String text; // "listeye ekledi: Süt"
  final DateTime at;

  IconData get icon => switch (kind) {
    'shopping' => Icons.shopping_cart,
    'expense' => Icons.payments,
    'chore' => Icons.cleaning_services,
    'pantry' => Icons.kitchen,
    'receipt' => Icons.receipt_long,
    'bill' => Icons.event_repeat,
    'note' => Icons.push_pin,
    _ => Icons.person,
  };

  // "14:05", "Dün 14:05" ya da "18.12.2026"
  String get timeText {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final clock =
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    if (day == today) return clock;
    if (day == today.subtract(const Duration(days: 1))) return 'Dün $clock';
    return formatDate(at);
  }
}

extension ActivityApi on Api {
  // Son 30 gün, en yenisi önce.
  Future<List<Activity>> activity(String homeId) async {
    final data = await send('GET', '/homes/$homeId/activity') as List<dynamic>;
    return [for (final a in data) Activity.fromJson(a as Map<String, dynamic>)];
  }
}

// Akıştaki bir satır. Hem ev ekranında hem tam listede kullanılır.
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity});

  final Activity activity;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(activity.icon),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: activity.userName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: ' ${activity.text}'),
          ],
        ),
      ),
      trailing: Text(activity.timeText),
    );
  }
}