// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ceylon_trip_planner/main.dart';

void main() {
  testWidgets('App opens on the login screen', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Welcome Back'), findsOneWidget);
  });

  // Test 01 - Dashboard Title

  testWidgets('Dashboard displays application title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

    expect(find.text('Ceylon Trip Planner'), findsOneWidget);
  });

  // Test 02 - My Trips Button

  testWidgets('Dashboard displays My Trips button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

    expect(find.text('My Trips'), findsOneWidget);
  });

  // Test 03 - Upcoming Trip Section

  testWidgets('Dashboard displays recent trip section', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

    expect(find.text('Recent Trip'), findsOneWidget);
  });

  // Test 04 - Add Trip Screen

  testWidgets('Add Trip screen displays Save button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AddTripScreen()));

    expect(find.text('Save'), findsOneWidget);
  });

  // Test 05 - Empty Field Validation

  testWidgets('Empty trip fields display validation errors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AddTripScreen()));

    await tester.tap(find.text('Save'));

    await tester.pump();

    expect(find.text('Enter a trip name'), findsOneWidget);

    expect(find.text('Enter a destination'), findsOneWidget);
  });
}
