import 'package:material_ui/material_ui.dart';

import 'add_expense_screen.dart';
import 'api.dart';
import 'budget_screen.dart';
import 'expenses.dart';
import 'live.dart';
import 'receipts.dart' show formatDate, formatKurus;

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.home});

  final Home home;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late final LiveConnection _live;
  List<Expense>? _expenses;
  DebtSummary? _debts;
  Map<String, int> _totals = {};
  Map<String, int> _budgets = {}; // Kategori başına aylık sınır.

  // Gösterilen ay. Borçlar ise her zaman bugüne kadarki toplamdır.
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isThisMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }
  String? _error;
  int _lastLoad = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveConnection(widget.home.id, _load);
  }

  @override
  void dispose() {
    _live.close();
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_lastLoad;
    try {
      final expenses = await api.expenses(widget.home.id, month: _month);
      final debts = await api.debts(widget.home.id);
      final totals = await api.monthTotals(widget.home.id);
      final budgets = await api.budgets(widget.home.id);
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _budgets = budgets;
        _expenses = expenses;
        _debts = debts;
        _totals = totals;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  void _changeMonth(int step) {
    setState(() {
      _month = DateTime(_month.year, _month.month + step);
      _expenses = null; // Yeni ay yüklenirken eskisi görünmesin.
    });
    _load();
  }

  Widget _monthPicker() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Önceki ay',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _changeMonth(-1),
        ),
        Expanded(
          child: Text(
            monthText(_month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Sonraki ay',
          icon: const Icon(Icons.chevron_right),
          onPressed: _isThisMonth ? null : () => _changeMonth(1),
        ),
      ],
    );
  }

  // "Geçen aydan %12 fazla"
  String? _comparison(int total) {
    final previous = _totals[monthKey(DateTime(_month.year, _month.month - 1))];
    if (previous == null || previous == 0) return null;
    final percent = ((total - previous) * 100 / previous).round();
    if (percent == 0) return 'Geçen ayla aynı';
    return 'Geçen aydan %${percent.abs()} ${percent > 0 ? 'fazla' : 'az'}';
  }

  // expense verilirse düzenleme ekranı açılır.
  Future<void> _open([Expense? expense]) async {
    final debts = _debts;
    if (debts == null) return;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AddExpenseScreen(home: widget.home, debts: debts, expense: expense),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  // 0: rahat, 1: %80'i geçti, 2: aşıldı.
  int _level(int spent, int limit) =>
      spent >= limit ? 2 : (spent * 10 >= limit * 8 ? 1 : 0);

  Future<void> _openBudget() async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => BudgetScreen(home: widget.home, budgets: _budgets),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  // Onay ister, işlemi yapar, sonra listeyi yeniler.
  Future<void> _confirm({
    required String title,
    required String text,
    required String button,
    required Future<void> Function() action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(button),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    }
    if (mounted) await _load();
  }

  Widget _debtCard(DebtSummary debts) {
    final colors = Theme.of(context).colorScheme;
    final mine = debts.myKurus;
    final status = switch (mine) {
      > 0 => '${formatKurus(mine)} alacaklısın',
      < 0 => '${formatKurus(-mine)} borçlusun',
      _ => 'Borcun yok',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: mine < 0 ? colors.error : colors.primary,
              ),
            ),
            for (final transfer in debts.transfers)
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        '${transfer.fromName} → ${transfer.toName}: '
                        '${formatKurus(transfer.kurus)}',
                      ),
                    ),
                  ),
                  if (transfer.from == debts.me || transfer.to == debts.me)
                    TextButton(
                      onPressed: () => _confirm(
                        title: 'Para verildi mi?',
                        text:
                            '${transfer.fromName} → ${transfer.toName}: '
                            '${formatKurus(transfer.kurus)}\n\n'
                            'Uygulama para göndermez, sadece borcu kapatır.',
                        button: 'Ödeştik',
                        action: () => api.settle(widget.home.id, transfer),
                      ),
                      child: const Text('Ödeştik'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // Seçilen ayda hangi kategoriye ne kadar gitti?
  Widget _monthCard(List<Expense> expenses) {
    final totals = <Category, int>{};
    var total = 0;
    for (final expense in expenses) {
      total += expense.amountKurus;
      totals[expense.category] =
          (totals[expense.category] ?? 0) + expense.amountKurus;
    }
    // Bütçesi olan kategori, harcama olmasa da görünür (0 / 3.000 TL).
    for (final id in _budgets.keys) {
      totals.putIfAbsent(categoryOf(id), () => 0);
    }
    if (totals.isEmpty) return const SizedBox.shrink();

    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final comparison = _comparison(total);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_isThisMonth ? 'Bu ay' : monthNames[_month.month - 1]} '
              'evce: ${formatKurus(total)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (comparison != null) Text(comparison),
            for (final entry in sorted) ..._categoryRow(entry.key, entry.value, total),
          ],
        ),
      ),
    );
  }

  // Bütçesi varsa "2.400 / 3.000 TL" ve doluluk, yoksa ayın içindeki payı.
  List<Widget> _categoryRow(Category category, int spent, int total) {
    final limit = _budgets[category.id];
    final colors = Theme.of(context).colorScheme;
    Color? color;
    if (limit != null) {
      color = switch (_level(spent, limit)) {
        2 => colors.error,
        1 => Colors.orange,
        _ => null,
      };
    }
    return [
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: Text(category.label)),
          Text(
            limit == null
                ? formatKurus(spent)
                : '${formatKurus(spent).replaceAll(' TL', '')} / ${formatKurus(limit)}',
            style: TextStyle(color: color),
          ),
        ],
      ),
      const SizedBox(height: 4),
      LinearProgressIndicator(
        value: limit == null
            ? (total == 0 ? 0 : spent / total)
            : (spent / limit).clamp(0.0, 1.0),
        color: color,
      ),
    ];
  }

  Widget _expenseCard(Expense expense) {
    return Card(
      child: ListTile(
        leading: Icon(expense.category.icon),
        title: Text('${expense.title}: ${formatKurus(expense.amountKurus)}'),
        subtitle: Text(
                    'Kasada ödeyen: ${expense.paidBy} • ${formatDate(expense.spentOn)}\n'
          'Bölüşen: ${expense.sharedWith.join(', ')}\n'
          'Senin payın: ${formatKurus(expense.myShareKurus)}'
          '${expense.isMine && expense.locked ? '\nİçindeki biri evden ayrıldı, değiştirilemez' : ''}',
        ),
        onTap: expense.canEdit ? () => _open(expense) : null,
        trailing: expense.canEdit
            ? IconButton(
                tooltip: 'Sil',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirm(
                  title: 'Masraf silinsin mi?',
                  text: '${expense.title} silinecek, borçlar yeniden '
                      'hesaplanacak.',
                  button: 'Sil',
                  action: () => api.deleteExpense(widget.home.id, expense.id),
                ),
              )
            : null,
      ),
    );
  }

  Widget _body() {
    final expenses = _expenses;
    final debts = _debts;
    if (debts == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (debts != null) _debtCard(debts),
          const SizedBox(height: 8),
          _monthPicker(),
          if (expenses == null && _error == null)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (expenses != null) _monthCard(expenses),
          if (expenses != null && expenses.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text('Bu ayda masraf yok', textAlign: TextAlign.center),
            ),
          for (final expense in expenses ?? <Expense>[]) _expenseCard(expense),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Masraflar'),
        actions: [
          IconButton(
            tooltip: 'Aylık bütçe',
            icon: const Icon(Icons.savings),
            onPressed: _debts == null ? null : _openBudget,
          ),
        ],
      ),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _debts == null ? null : _open,
        icon: const Icon(Icons.add),
        label: const Text('Masraf ekle'),
      ),
    );
  }
}