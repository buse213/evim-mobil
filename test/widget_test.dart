import 'package:evim/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Giriş ekranı açılır', (tester) async {
    await tester.pumpWidget(const EvimApp());
    expect(find.text('Giriş yap'), findsOneWidget);
  });
}