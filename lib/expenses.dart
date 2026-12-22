import 'package:material_ui/material_ui.dart';

import 'api.dart';

class Category {
  const Category(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const categories = [
  Category('market', 'Market', Icons.shopping_basket),
  Category('fatura', 'Fatura', Icons.bolt),
  Category('kira', 'Kira', Icons.home),
  Category('ulasim', 'Ulaşım', Icons.directions_bus),
  Category('eglence', 'Eğlence', Icons.movie),
  Category('diger', 'Diğer', Icons.more_horiz),
];

Category categoryOf(String id) =>
    categories.firstWhere((c) => c.id == id, orElse: () => categories.last);

class Expense {
  Expense({
    required this.id,
    required this.title,
    required this.category,
    required this.amountKurus,
    required this.spentOn,
    required this.paidBy,
    required this.sharedWith,
    required this.myShareKurus,
    required this.isMine,
    required this.paidById,
    required this.participantIds,
    required this.locked,
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    title: json['title'] as String,
    category: categoryOf(json['category'] as String),
    amountKurus: json['amount_kurus'] as int,
    spentOn: DateTime.parse(json['spent_on'] as String),
    paidBy: json['paid_by'] as String,
    sharedWith: (json['shared_with'] as List<dynamic>).cast<String>(),
    myShareKurus: json['my_share_kurus'] as int,
    isMine: json['is_mine'] as bool,
    paidById: json['paid_by_id'] as String,
    participantIds: (json['participant_ids'] as List<dynamic>).cast<String>(),
    locked: json['locked'] as bool,
  );

  final String id;
  final String title;
  final Category category;
  final int amountKurus;
  final DateTime spentOn;
  final String paidBy;
  final List<String> sharedWith;
  final int myShareKurus;
  final bool isMine;
  final String paidById;
  final List<String> participantIds;
  final bool locked; // İçindeki biri evden ayrıldıysa değiştirilemez.

  bool get canEdit => isMine && !locked;
}

// Artıysa alacaklı, eksiyse borçlu.
class Balance {
  Balance({required this.userId, required this.name, required this.kurus});

  factory Balance.fromJson(Map<String, dynamic> json) => Balance(
    userId: json['user_id'] as String,
    name: json['name'] as String,
    kurus: json['balance_kurus'] as int,
  );

  final String userId;
  final String name;
  final int kurus;
}

class Transfer {
  Transfer({
    required this.from,
    required this.fromName,
    required this.to,
    required this.toName,
    required this.kurus,
  });

  factory Transfer.fromJson(Map<String, dynamic> json) => Transfer(
    from: json['from'] as String,
    fromName: json['from_name'] as String,
    to: json['to'] as String,
    toName: json['to_name'] as String,
    kurus: json['amount_kurus'] as int,
  );

  final String from;
  final String fromName;
  final String to;
  final String toName;
  final int kurus;
}

const monthNames = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];

// "2026-12"
String monthKey(DateTime month) =>
    '${month.year}-${month.month.toString().padLeft(2, '0')}';

// "Aralık 2026"
String monthText(DateTime month) =>
    '${monthNames[month.month - 1]} ${month.year}';

class DebtSummary {
  DebtSummary({
    required this.me,
    required this.balances,
    required this.transfers,
  });

  final String me;
  final List<Balance> balances;
  final List<Transfer> transfers;

  int get myKurus {
    for (final balance in balances) {
      if (balance.userId == me) return balance.kurus;
    }
    return 0;
  }
}

extension ExpensesApi on Api {
  // month verilirse sadece o ayın masrafları gelir.
  Future<List<Expense>> expenses(String homeId, {DateTime? month}) async {
    final query = month == null ? '' : '?month=${monthKey(month)}';
    final data =
        await send('GET', '/homes/$homeId/expenses$query') as List<dynamic>;
    return [for (final e in data) Expense.fromJson(e as Map<String, dynamic>)];
  }

  // Kategori başına aylık sınır: {"market": 300000}
  Future<Map<String, int>> budgets(String homeId) async {
    final data =
        await send('GET', '/homes/$homeId/budgets') as Map<String, dynamic>;
    return data.map((key, value) => MapEntry(key, value as int));
  }

  // Bütün bütçeler bununla değişir. Listede olmayanın sınırı kalkar.
  Future<void> saveBudgets(String homeId, Map<String, int> budgets) =>
      send('PUT', '/homes/$homeId/budgets', budgets);

  // Ay ay toplamlar: {"2026-12": 125000, "2026-11": 98000}
  Future<Map<String, int>> monthTotals(String homeId) async {
    final data =
        await send('GET', '/homes/$homeId/expenses/months') as List<dynamic>;
    return {
      for (final m in data.cast<Map<String, dynamic>>())
        m['month'] as String: m['total_kurus'] as int,
    };
  }

  Future<DebtSummary> debts(String homeId) async {
    final data =
        await send('GET', '/homes/$homeId/balances') as Map<String, dynamic>;
    return DebtSummary(
      me: data['me'] as String,
      balances: [
        for (final b in data['balances'] as List<dynamic>)
          Balance.fromJson(b as Map<String, dynamic>),
      ],
      transfers: [
        for (final t in data['transfers'] as List<dynamic>)
          Transfer.fromJson(t as Map<String, dynamic>),
      ],
    );
  }

  // expenseId verilirse o masraf değiştirilir, yoksa yenisi eklenir.
  Future<void> saveExpense(
    String homeId, {
    String? expenseId,
    required String title,
    required String category,
    required int amountKurus,
    required DateTime spentOn,
    required String paidBy,
    required List<String> participants,
    // Alışveriş listesinden geliyorsa, masrafla birlikte listeden kalkacaklar.
    List<String>? shoppingItems,
  }) {
    final body = <String, Object>{
      'shopping_items': ?shoppingItems,
      'title': title,
      'category': category,
      'amount_kurus': amountKurus,
      'spent_on': spentOn.toIso8601String().substring(0, 10),
      'paid_by': paidBy,
      'participants': participants,
    };
    return expenseId == null
        ? send('POST', '/homes/$homeId/expenses', body)
        : send('PUT', '/homes/$homeId/expenses/$expenseId', body);
  }

  Future<void> deleteExpense(String homeId, String expenseId) =>
      send('DELETE', '/homes/$homeId/expenses/$expenseId');

  Future<void> settle(String homeId, Transfer transfer) =>
      send('POST', '/homes/$homeId/settlements', {
        'from': transfer.from,
        'to': transfer.to,
        'amount_kurus': transfer.kurus,
      });
}