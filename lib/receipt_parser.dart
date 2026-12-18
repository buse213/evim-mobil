// Fişten okunan bir satır ve fotoğraftaki yeri.
class OcrLine {
  OcrLine(this.text, this.left, this.top, this.bottom);

  final String text;
  final double left;
  final double top;
  final double bottom;

  double get center => (top + bottom) / 2;
}

class ScannedReceipt {
  ScannedReceipt({this.store, this.amountKurus, this.date});

  final String? store;
  final int? amountKurus;
  final DateTime? date;
}

ScannedReceipt parseReceipt(List<OcrLine> lines, {DateTime? now}) {
  final rows = _rows(lines);
  return ScannedReceipt(
    store: _findStore(rows),
    amountKurus: _findTotal(rows),
    date: _findDate(rows, now ?? DateTime.now()),
  );
}

// "TOPLAM" solda, tutar sağda ayrı okunur. Aynı hizadakileri birleştirir.
List<String> _rows(List<OcrLine> lines) {
  final sorted = [...lines]..sort((a, b) => a.center.compareTo(b.center));
  final rows = <List<OcrLine>>[];
  for (final line in sorted) {
    final first = rows.isEmpty ? null : rows.last.first;
    if (first != null &&
        (line.center - first.center).abs() <
            (first.bottom - first.top) * 0.6) {
      rows.last.add(line);
    } else {
      rows.add([line]);
    }
  }
  return [
    for (final row in rows)
      (row..sort((a, b) => a.left.compareTo(b.left)))
          .map((line) => line.text)
          .join(' '),
  ];
}

// Mağaza adı genelde fişin en üstündeki yazıdır.
String? _findStore(List<String> rows) {
  final letter = RegExp('[A-Za-zÇĞİÖŞÜçğıöşü]');
  final skip = RegExp('FATURA|F[İI][ŞS]|TE[ŞS]EKK|HO[ŞS]');
  for (final row in rows) {
    if (letter.allMatches(row).length >= 3 &&
        !skip.hasMatch(row.toUpperCase())) {
      return row.trim();
    }
  }
  return null;
}

int? _findTotal(List<String> rows) {
  final label = RegExp('TOPLAM|[ÖO]DENECEK');
  final skip = RegExp(r'\bARA\b|KDV|[İI]ND[İI]R');
  final amount = RegExp(
    r'(?<![\d.,])(\d{1,3}(?:\.\d{3})+|\d{1,9})\s?[.,]\s?(\d{2})(?!\d)',
  );
  int? best;
  for (final row in rows) {
    final text = row.toUpperCase();
    if (!label.hasMatch(text) || skip.hasMatch(text)) continue;
    final matches = amount.allMatches(text);
    if (matches.isEmpty) continue;
    final lira = int.parse(matches.last.group(1)!.replaceAll('.', ''));
    final kurus = lira * 100 + int.parse(matches.last.group(2)!);
    if (best == null || kurus > best) best = kurus;
  }
  return best;
}

DateTime? _findDate(List<String> rows, DateTime now) {
  final pattern = RegExp(
    r'(?<!\d)(\d{1,2})\s?[./-]\s?(\d{1,2})\s?[./-]\s?(20\d{2}|\d{2})(?!\d)',
  );
  for (final row in rows) {
    for (final match in pattern.allMatches(row)) {
      final day = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      var year = int.parse(match.group(3)!);
      if (year < 100) year += 2000;
      final date = DateTime(year, month, day);
      // 31 Şubat gibi olmayan tarihleri ve geleceği ele.
      if (date.month == month && date.day == day && !date.isAfter(now)) {
        return date;
      }
    }
  }
  return null;
}