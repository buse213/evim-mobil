import 'package:evim/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 18);

  test('Mağaza, toplam ve tarihi bulur', () {
    final result = parseReceipt([
      OcrLine('TEKNOSA A.Ş.', 100, 10, 40),
      OcrLine('TARİH: 05/12/2026', 10, 80, 100),
      OcrLine('KULAKLIK %20', 10, 200, 220),
      OcrLine('*1.299,90', 400, 202, 222),
      OcrLine('TOPKDV', 10, 260, 280),
      OcrLine('*216,65', 400, 260, 280),
      OcrLine('TOPLAM', 10, 300, 320),
      OcrLine('*1.299,90', 400, 304, 324),
    ], now: now);
    expect(result.store, 'TEKNOSA A.Ş.');
    expect(result.amountKurus, 129990);
    expect(result.date, DateTime(2026, 12, 5));
  });

  test('Ara toplam ve KDV toplamını karıştırmaz', () {
    final result = parseReceipt([
      OcrLine('ARA TOPLAM 900,00', 10, 90, 110),
      OcrLine('TOPLAM 799.50 TL', 10, 120, 140),
      OcrLine('TOPLAM KDV 99999,00', 10, 150, 170),
    ], now: now);
    expect(result.amountKurus, 79950);
  });

  test('Okunamayan bilgiyi uydurmaz', () {
    final result = parseReceipt([
      OcrLine('31.02.2026', 10, 0, 20),
    ], now: now);
    expect(result.store, isNull);
    expect(result.amountKurus, isNull);
    expect(result.date, isNull);
  });
}