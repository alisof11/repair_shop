import 'package:flutter_test/flutter_test.dart';
import 'package:repair_shop/main.dart';

void main() {
  testWidgets('RepairShopApp builds smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const RepairShopApp());
    expect(find.byType(RepairShopApp), findsOneWidget);
  });
}