import 'package:counter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the entrance timeline actually animates', (tester) async {
    await tester.pumpWidget(const LoomApp());

    // first frame: the fade-in starts at zero opacity
    // the nearest FadeTransition is the generated one; flutter's own
    // widgets also use fades, so take the innermost.
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('tap to count'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, lessThan(1));

    // let the timeline finish
    await tester.pumpAndSettle();
    final done = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('tap to count'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(done.opacity.value, 1.0);
  });

  testWidgets('state still works under the motion layer', (tester) async {
    await tester.pumpWidget(const LoomApp());
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.text('add one'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
