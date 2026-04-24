import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dockhub/widgets/neo_button.dart';

void main() {
  testWidgets('NeoButton renders label and responds to tap',
      (WidgetTester tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: NeoButton(
              label: 'TAP ME',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('TAP ME'), findsOneWidget);
    await tester.tap(find.text('TAP ME'));
    await tester.pump();
    expect(tapped, isTrue);
  });
}
