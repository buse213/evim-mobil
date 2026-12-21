import 'package:material_ui/material_ui.dart';

import 'activity.dart';
import 'api.dart';
import 'live.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.home});

  final Home home;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final LiveConnection _live;
  List<Activity>? _activity;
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
      final activity = await api.activity(widget.home.id);
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _activity = activity;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  Widget _body() {
    final activity = _activity;
    if (activity == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('$_error. Yenilemek için aşağı çek.'),
            ),
          if (activity != null && activity.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text(
                'Son 30 günde bir şey olmamış',
                textAlign: TextAlign.center,
              ),
            ),
          for (final item in activity ?? <Activity>[])
            ActivityTile(activity: item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Son olanlar')),
      body: _body(),
    );
  }
}