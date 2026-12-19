import 'api.dart';
import 'expenses.dart';

class Bill {
  Bill({
    required this.id,
    required this.title,
    required this.category,
    required this.amountKurus,
    required this.periodMonths,
    required this.nextDue,
    required this.sharedWith,
    required this.isMine,
  });

  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
    id: json['id'] as String,
    title: json['title'] as String,
    category: categoryOf(json['category'] as String),
    amountKurus: json['amount_kurus'] as int?,
    periodMonths: json['period_months'] as int,
    nextDue: DateTime.parse(json['next_due'] as String),
    sharedWith: (json['shared_with'] as List<dynamic>).cast<String>(),
    isMine: json['is_mine'] as bool,
  );

  final String id;
  final String title;
  final Category category;
  final int? amountKurus; // Her ay değişiyorsa null.
  final int periodMonths;
  final DateTime nextDue;
  final List<String> sharedWith; // Boşsa evdeki herkes.
  final bool isMine;

  String get sharedText => sharedWith.isEmpty ? 'Herkes' : sharedWith.join(', ');

  // Ödeme gününe kaç gün kaldı? Eksiyse gecikmiş.
  int get daysLeft {
    final now = DateTime.now();
    return DateTime.utc(
      nextDue.year,
      nextDue.month,
      nextDue.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }
}

extension BillsApi on Api {
  Future<List<Bill>> bills(String homeId) async {
    final data = await send('GET', '/homes/$homeId/bills') as List<dynamic>;
    return [for (final b in data) Bill.fromJson(b as Map<String, dynamic>)];
  }

  // participants boşsa evdeki herkes bölüşür.
  Future<void> addBill(
    String homeId, {
    required String title,
    required String category,
    required int? amountKurus,
    required int periodMonths,
    required DateTime nextDue,
    required List<String> participants,
  }) => send('POST', '/homes/$homeId/bills', {
    'title': title,
    'category': category,
    'amount_kurus': ?amountKurus,
    'period_months': periodMonths,
    'next_due': _isoDate(nextDue),
    'participants': participants,
  });

  Future<void> deleteBill(String homeId, String billId) =>
      send('DELETE', '/homes/$homeId/bills/$billId');

  Future<void> payBill(String homeId, Bill bill, int amountKurus) =>
      send('POST', '/homes/$homeId/bills/${bill.id}/pay', {
        'amount_kurus': amountKurus,
        'due': _isoDate(bill.nextDue),
      });
}

String _isoDate(DateTime d) => d.toIso8601String().substring(0, 10);