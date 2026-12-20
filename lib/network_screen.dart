import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'live.dart';
import 'network.dart';
import 'receipts.dart' show formatDate;

class NetworkScreen extends StatefulWidget {
  const NetworkScreen({super.key, required this.home});

  final Home home;

  @override
  State<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends State<NetworkScreen> {
  late final LiveConnection _live;
  HomeNetwork? _network;
  String? _error;
  int _lastLoad = 0;

  bool get _isOwner => widget.home.role == 'owner';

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
      final network = await api.network(widget.home.id);
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _network = network;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  // İşlemi yapar, hata olursa gösterir, sonra listeyi yeniler.
  Future<void> _run(Future<void> Function() action) async {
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

  Future<void> _pair() => _run(() async {
    final code = await api.pairingCode(widget.home.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bilgisayarı bağla'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bilgisayarda backend klasöründe şunu yaz:'),
            const SizedBox(height: 12),
            SelectableText(
              'go run ./agent bagla $code',
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            const SizedBox(height: 12),
            const Text('Kod 10 dakika geçerli ve bir kez kullanılır.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  });

  Future<void> _rename(NetworkDevice device) async {
    var text = device.label;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bu cihaz kimin?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${device.details}\n${device.mac}'),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: text,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'İsim (Salondaki TV gibi)',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => text = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Tanıyorum'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => api.nameDevice(widget.home.id, device.mac, text));
  }

  IconData _icon(NetworkDevice device) {
    final kind = device.kind;
    if (kind.contains('modem')) return Icons.router;
    if (kind.contains('bilgisayar') || kind.contains('Linux')) {
      return Icons.computer;
    }
    if (kind.contains('telefon') || kind.contains('iPhone')) {
      return Icons.smartphone;
    }
    if (kind.contains('TV')) return Icons.tv;
    if (kind.contains('yazıcı')) return Icons.print;
    if (kind.contains('kamera')) return Icons.videocam;
    return Icons.devices_other;
  }

  Widget _tile(NetworkDevice device) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(
          _icon(device),
          color: device.online ? colors.primary : colors.outline,
        ),
        title: Text(device.title),
        subtitle: Text(device.details),
        onTap: () => _rename(device),
        trailing: IconButton(
          tooltip: 'Listeden sil',
          icon: const Icon(Icons.delete_outline),
          onPressed: () =>
              _run(() => api.forgetDevice(widget.home.id, device.mac)),
        ),
      ),
    );
  }

  List<Widget> _section(
    String title,
    Iterable<NetworkDevice> devices, {
    Color? color,
  }) {
    if (devices.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          '$title (${devices.length})',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: color),
        ),
      ),
      for (final device in devices) _tile(device),
    ];
  }

  Widget _statusCard(HomeNetwork network) {
    final last = network.lastReport;
    if (last == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.hourglass_empty),
          title: Text('Henüz tarama yapılmadı'),
          subtitle: Text('Bilgisayarda: go run ./agent izle'),
        ),
      );
    }
    final fresh =
        DateTime.now().difference(last) < const Duration(minutes: 15);
    final online = network.devices.where((d) => d.online).length;
    final time =
        '${last.hour.toString().padLeft(2, '0')}:'
        '${last.minute.toString().padLeft(2, '0')}';
    return Card(
      child: ListTile(
        leading: Icon(fresh ? Icons.wifi : Icons.wifi_off),
        title: Text(fresh ? '$online cihaz bağlı' : 'Tarayıcı çalışmıyor'),
        subtitle: Text('Son tarama: ${formatDate(last)} $time'),
      ),
    );
  }

  Widget _intro() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Wi-Fi'ında kimler var?",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Evdeki bir bilgisayar ağı düzenli tarar, bağlı cihazları '
              'burada görürsün. Tanımadığın biri varsa en üstte çıkar.',
            ),
            const SizedBox(height: 16),
            if (_isOwner)
              FilledButton.icon(
                onPressed: _pair,
                icon: const Icon(Icons.link),
                label: const Text('Bilgisayarı bağla'),
              )
            else
              const Text('Bilgisayarı sadece ev sahibi bağlayabilir.'),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final network = _network;
    if (network == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final devices = network?.devices ?? const <NetworkDevice>[];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (network != null && !network.paired) _intro(),
          if (network != null && network.paired) _statusCard(network),
          ..._section(
            'Tanınmayan',
            devices.where((d) => !d.known),
            color: Theme.of(context).colorScheme.error,
          ),
          ..._section('Bağlı', devices.where((d) => d.known && d.online)),
          ..._section(
            'Şu an bağlı değil',
            devices.where((d) => d.known && !d.online),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Evdeki ağ'),
        actions: [
          if (_isOwner && (_network?.paired ?? false))
            IconButton(
              tooltip: 'Başka bilgisayar bağla',
              icon: const Icon(Icons.link),
              onPressed: _pair,
            ),
        ],
      ),
      body: _body(),
    );
  }
}