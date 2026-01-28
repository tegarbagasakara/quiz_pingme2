import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_pingme/main.dart'; // Pastikan nama package sesuai

void main() {
  testWidgets('Counter infiltration test', (WidgetTester tester) async {
    await tester.pumpWidget(const PingMeApp());
  });
}