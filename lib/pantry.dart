import 'api.dart';

class PantryItem {
  PantryItem({
    required this.id,
    required this.name,
    required this.expiresOn,
    required this.addedBy,
  });

  factory PantryItem.fromJson(Map<String, dynamic> json) {
    final expires = json['expires_on'] as String?;
    return PantryItem(
      id: json['id'] as String,
      name: json['name'] as String,
      expiresOn: expires == null ? null : DateTime.parse(expires),
      addedBy: json['added_by'] as String,
    );
  }

  final String id;
  final String name;
  final DateTime? expiresOn;
  final String addedBy;

  // Son kullanma tarihine kaç gün kaldı? Tarih yoksa null.
  int? get daysLeft {
    final date = expiresOn;
    if (date == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }
}

extension PantryApi on Api {
  Future<List<PantryItem>> pantry(String homeId) async {
    final data = await send('GET', '/homes/$homeId/pantry') as List<dynamic>;
    return [
      for (final i in data) PantryItem.fromJson(i as Map<String, dynamic>),
    ];
  }

  // Barkod daha önce öğrenildiyse ürünün adı, yoksa null.
  Future<String?> productName(String homeId, String barcode) async {
    try {
      final data = await send('GET', '/homes/$homeId/products/$barcode');
      return (data as Map<String, dynamic>)['name'] as String;
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<void> addPantryItem(
    String homeId, {
    required String name,
    required String? barcode,
    required DateTime? expiresOn,
  }) => send('POST', '/homes/$homeId/pantry', {
    'name': name,
    'barcode': ?barcode,
    if (expiresOn != null) 'expires_on': _isoDate(expiresOn),
  });

  Future<void> updatePantryItem(
    String homeId,
    String itemId, {
    required String name,
    required DateTime? expiresOn,
  }) => send('PUT', '/homes/$homeId/pantry/$itemId', {
    'name': name,
    'expires_on': expiresOn == null ? '' : _isoDate(expiresOn),
  });

  Future<void> finishPantryItem(
    String homeId,
    String itemId, {
    required bool buy,
  }) => send('POST', '/homes/$homeId/pantry/$itemId/finish', {'buy': buy});
}

String _isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';