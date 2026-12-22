// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ablaut_app/main.dart';
import 'package:ablaut_app/screens/home_screen.dart';

void main() {
  testWidgets('Home screen opens', (WidgetTester tester) async {
    await tester.pumpWidget(const AblautApp());

    expect(find.text('ablaut'), findsOneWidget);
    expect(
      find.text(
        'Join live translated audio from an ablaut server, then keep your favorite listener links ready.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    expect(find.text('My favorites'), findsOneWidget);
    expect(find.text('Check for updates'), findsOneWidget);
    expect(find.text('GitHub repository'), findsOneWidget);
    expect(find.text('Manual link'), findsNothing);
  });

  testWidgets('iOS never offers the Android APK', (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(const AblautApp());

      expect(find.text('Check for updates'), findsNothing);
      expect(find.text('Checking for updates...'), findsNothing);
      expect(find.text('GitHub repository'), findsNothing);
      expect(find.text('Privacy policy'), findsOneWidget);
      expect(find.text('Report a problem'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('a problem report is a readable draft to the support address', () {
    final uri = problemReportUri(version: 'Version 1.2.3 (4)', system: 'ios 26');

    expect(uri.scheme, 'mailto');
    expect(uri.path, 'vasile@silvans.ch');
    expect(uri.toString(), isNot(contains('+')));
    expect(uri.queryParameters['body'], contains('Version 1.2.3 (4)\nios 26'));
  });
}
