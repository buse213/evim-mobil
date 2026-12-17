import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'shopping_screen.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.home});

  final Home home;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late final Future<List<Member>> _members = api.members(widget.home.id);

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.home.inviteCode));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Kod kopyalandı')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.home.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.shopping_cart),
              title: const Text('Alışveriş listesi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ShoppingScreen(home: widget.home),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              title: const Text('Davet kodu'),
              subtitle: Text(
                widget.home.inviteCode,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              trailing: IconButton(
                tooltip: 'Kopyala',
                icon: const Icon(Icons.copy),
                onPressed: _copyCode,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Üyeler', style: Theme.of(context).textTheme.titleMedium),
          FutureBuilder<List<Member>>(
            future: _members,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text(errorText(snapshot.error!));
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return Column(
                children: [
                  for (final member in snapshot.data!)
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: Text(member.name),
                      subtitle: Text(roleText(member.role)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}