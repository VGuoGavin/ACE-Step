import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/main.dart';

void main() {
  testWidgets('app boots', (WidgetTester tester) async {
    await tester.pumpWidget(const AfwaApp());
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
