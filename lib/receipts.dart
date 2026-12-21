import 'api.dart';

class Receipt {
  Receipt({
    required this.id,
    required this.product,
    required this.store,
    required this.amountKurus,
    required this.purchaseDate,
    required this.warrantyMonths,
    required this.warrantyEnd,
    required this.isPrivate,
    required this.addedBy,
    required this.isMine,
    required this.hasPhoto,
  });

  factory Receipt.fromJson(Map<String, dynamic> json) {
    final end = json['warranty_end'] as String?;
    return Receipt(
      id: json['id'] as String,
      product: json['product'] as String,
      store: json['store'] as String,
      amountKurus: json['amount_kurus'] as int?,
      purchaseDate: DateTime.parse(json['purchase_date'] as String),
      warrantyMonths: json['warranty_months'] as int,
      warrantyEnd: end == null ? null : DateTime.parse(end),
      isPrivate: json['is_private'] as bool,
      addedBy: json['added_by'] as String,
      isMine: json['is_mine'] as bool,
      hasPhoto: json['has_photo'] as bool,
    );
  }

  final String id;
  final String product;
  final String store;
  final int? amountKurus;
  final DateTime purchaseDate;
  final int warrantyMonths;
  final DateTime? warrantyEnd;
  final bool isPrivate;
  final String addedBy;
  final bool isMine;
  final bool hasPhoto;

  // Garantinin bitmesine kaç gün kaldı? Garanti yoksa null.
  int? get daysLeft {
    final end = warrantyEnd;
    if (end == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }
}

extension ReceiptsApi on Api {
  Future<List<Receipt>> receipts(String homeId) async {
    final data = await send('GET', '/homes/$homeId/receipts') as List<dynamic>;
    return [for (final r in data) Receipt.fromJson(r as Map<String, dynamic>)];
  }

  // receiptId verilirse o fiş değiştirilir, yoksa yenisi eklenir.
  // Fişin kimliğini döndürür (fotoğraf yüklemek için).
  Future<String> saveReceipt(
    String homeId, {
    String? receiptId,
    required String product,
    required String store,
    required int? amountKurus,
    required DateTime purchaseDate,
    required int warrantyMonths,
    required bool isPrivate,
  }) async {
    final body = <String, Object>{
      'product': product,
      'store': store,
      'amount_kurus': ?amountKurus,
      'purchase_date':
          '${purchaseDate.year}-${_two(purchaseDate.month)}-${_two(purchaseDate.day)}',
      'warranty_months': warrantyMonths,
      'is_private': isPrivate,
    };
    final data = receiptId == null
        ? await send('POST', '/homes/$homeId/receipts', body)
        : await send('PUT', '/homes/$homeId/receipts/$receiptId', body);
    return (data as Map<String, dynamic>)['id'] as String;
  }

  Future<void> deleteReceipt(String homeId, String receiptId) =>
      send('DELETE', '/homes/$homeId/receipts/$receiptId');
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${_two(d.day)}.${_two(d.month)}.${d.year}';

// 129990 -> "1.299,90 TL"
String formatKurus(int kurus) {
  final lira = (kurus ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '.',
  );
  return '$lira,${_two(kurus % 100)} TL';
}

// "1.299,90", "1299.90" ve "1299" yazımlarını kuruşa çevirir.
// Anlaşılmazsa null döner.
int? parseKurus(String text) {
  var t = text.trim();
  if (t.contains(',') || RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  }
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(t);
  if (match == null) return null;
  final cents = (match.group(2) ?? '').padRight(2, '0');
  return int.parse(match.group(1)!) * 100 + int.parse(cents);
}