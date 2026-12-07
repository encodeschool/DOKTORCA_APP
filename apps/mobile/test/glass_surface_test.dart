import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/core/theme.dart';
import 'package:salomat/widgets/glass_surface.dart';

void main() {
  testWidgets('interactive tiles inside glass surfaces keep visible ink',
      (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: GlassSurface(
            child: ListTile(
              title: const Text('Open profile'),
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(ListTile));
    await tester.pump();

    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
