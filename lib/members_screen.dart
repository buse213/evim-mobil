import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'activity.dart';
import 'activity_screen.dart';
import 'api.dart';
import 'bills_screen.dart';
import 'chores_screen.dart';
import 'expenses_screen.dart';
import 'live.dart';
import 'network_screen.dart';
import 'notes_screen.dart';
import 'pantry_screen.dart';
import 'receipts_screen.dart';
import 'shopping_screen.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.home});

  final Home home;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late final LiveConnection _live;
  late String _inviteCode = widget.home.inviteCode;
  List<Member>? _members;
  List<Activity> _activity = [];
  String? _error;
  int _lastLoad = 0;

  // Ev sahibi ayrılınca rol değişebilir, o yüzden listeden bakılır.
  bool get _isOwner =>
      _members?.any((m) => m.isMe && m.role == 'owner') ?? false;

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
      final members = await api.members(widget.home.id);
      final activity = await api.activity(widget.home.id);
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _members = members;
        _activity = activity;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String title, String text, String button) async {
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
    return ok == true;
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: _inviteCode));
    if (mounted) _message('Kod kopyalandı');
  }

  Future<void> _renewCode() async {
    final ok = await _confirm(
      'Davet kodu yenilensin mi?',
      'Eski kod çalışmaz olur. Evdekiler etkilenmez.',
      'Yenile',
    );
    if (!ok) return;
    try {
      final code = await api.renewInviteCode(widget.home.id);
      if (mounted) setState(() => _inviteCode = code);
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  Future<void> _remove(Member member) async {
    final ok = await _confirm(
      '${member.name} evden çıkarılsın mı?',
      'Evle paylaştığı fişler ve masraf geçmişi kalır. '
          'Eski davet koduyla geri girmesin istiyorsan kodu da yenile.',
      'Çıkar',
    );
    if (!ok) return;
    try {
      await api.removeMember(widget.home.id, member.id);
      if (mounted) _message('${member.name} evden çıkarıldı');
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    await _load();
  }

  Future<void> _leave() async {
    final members = _members ?? const <Member>[];
    final String text;
    if (members.length <= 1) {
      text = 'Evde başka kimse yok. Ev ve içindeki her şey silinecek.';
    } else if (_isOwner) {
      text = 'Ev sahipliği en eski üyeye geçecek.';
    } else {
      text = 'Sadece senin gördüğün fişler silinecek.';
    }
    final ok = await _confirm('Evden ayrılmak istiyor musun?', text, 'Ayrıl');
    if (!ok) return;
    try {
      await api.leaveHome(widget.home.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  Widget _module(IconData icon, String title, Widget screen) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => screen)),
      ),
    );
  }

  // Son 3 olay ve tamamını gösteren bağlantı.
  Widget _activityCard() {
    if (_activity.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              'Son olanlar',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final item in _activity.take(3)) ActivityTile(activity: item),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ActivityScreen(home: widget.home),
                ),
              ),
              child: const Text('Tümünü gör'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberList() {
    final members = _members;
    if (_error != null) return Text('$_error');
    if (members == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        for (final member in members)
          ListTile(
            leading: const Icon(Icons.person),
            title: Text(member.isMe ? '${member.name} (sen)' : member.name),
            subtitle: Text(roleText(member.role)),
            trailing: _isOwner && !member.isMe
                ? IconButton(
                    tooltip: 'Evden çıkar',
                    icon: const Icon(Icons.person_remove),
                    onPressed: () => _remove(member),
                  )
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.home.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _activityCard(),
          _module(
            Icons.shopping_cart,
            'Alışveriş listesi',
            ShoppingScreen(home: widget.home),
          ),
          _module(
            Icons.cleaning_services,
            'Ev işleri',
            ChoresScreen(home: widget.home),
          ),
          _module(
            Icons.kitchen,
            'Dolapta ne var?',
            PantryScreen(home: widget.home),
          ),
          _module(
            Icons.payments,
            'Masraflar',
            ExpensesScreen(home: widget.home),
          ),
          _module(
            Icons.event_repeat,
            'Düzenli ödemeler',
            BillsScreen(home: widget.home),
          ),
          _module(
            Icons.receipt_long,
            'Fişler ve garantiler',
            ReceiptsScreen(home: widget.home),
          ),
          _module(
            Icons.push_pin,
            'Ev panosu',
            NotesScreen(home: widget.home),
          ),
          _module(
            Icons.wifi,
            'Evdeki ağ',
            NetworkScreen(home: widget.home),
          ),
          Card(
            child: ListTile(
              title: const Text('Davet kodu'),
              subtitle: Text(
                _inviteCode,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isOwner)
                    IconButton(
                      tooltip: 'Kodu yenile',
                      icon: const Icon(Icons.refresh),
                      onPressed: _renewCode,
                    ),
                  IconButton(
                    tooltip: 'Kopyala',
                    icon: const Icon(Icons.copy),
                    onPressed: _copyCode,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Üyeler', style: Theme.of(context).textTheme.titleMedium),
          _memberList(),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _members == null ? null : _leave,
            icon: Icon(Icons.logout, color: colors.error),
            label: Text('Evden ayrıl', style: TextStyle(color: colors.error)),
          ),
        ],
      ),
    );
  }
}