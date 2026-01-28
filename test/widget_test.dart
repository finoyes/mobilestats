// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:mobilestat/main.dart';

void main() {
  testWidgets('App loads and shows navigation bar', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MobileStatApp());

    // Verify that the navigation bar is present with expected tabs
    expect(find.text('Device'), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text('Battery'), findsOneWidget);
    expect(find.text('Sensors'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);

    // Verify the app bar shows the initial title
    expect(find.text('Device Info'), findsOneWidget);
  });
}
