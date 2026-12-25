import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/features/profile/profile_screen.dart';

void main() {
  testWidgets('password dialog keeps its controllers alive while closing',
      (tester) async {
    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const Scaffold(body: Text('Profile'));
          },
        ),
      ),
    );

    final result = showDialog<List<String>>(
      context: hostContext,
      builder: (_) => const ChangePasswordDialog(),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(3));

    Navigator.of(hostContext).pop();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(await result, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit profile dialog keeps its controller alive while closing',
      (tester) async {
    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const Scaffold(body: Text('Profile'));
          },
        ),
      ),
    );

    final result = showDialog<String>(
      context: hostContext,
      builder: (_) => const EditProfileDialog(initialName: 'Patient'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    Navigator.of(hostContext).pop();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(await result, isNull);
    expect(tester.takeException(), isNull);
  });
}
