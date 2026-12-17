import 'package:evim/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Oturum yoksa giriş ekranı açılır', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const EvimApp());
    await tester.pumpAndSettle();
    expect(find.text('Giriş yap'), findsOneWidget);
  });
}