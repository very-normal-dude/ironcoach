import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/widgets/iron_button.dart';
import 'package:iron_coach/data/repositories/auth_repository.dart';
import 'package:iron_coach/features/settings/presentation/change_password_screen.dart';

class _Auth extends Fake implements AuthRepository {
  int calls = 0;

  @override
  Future<void> changePassword(String current, String password) async {
    calls++;
    expect(password, 'new-password');
    if (current != 'old-password') {
      throw const ApiException(message: 'Incorrect', statusCode: 400);
    }
  }
}

void main() {
  testWidgets('checks confirmation locally and allows retry', (tester) async {
    final auth = _Auth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: ChangePasswordScreen()),
      ),
    );
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.obscureText, isTrue);
    }
    await tester.enterText(fields.at(0), 'wrong');
    await tester.enterText(fields.at(1), 'new-password');
    await tester.enterText(fields.at(2), 'mismatch');
    Future<void> submit() async {
      final button = find.byType(IronButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await submit();
    expect(auth.calls, 0);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    await tester.enterText(fields.at(2), 'new-password');
    await submit();
    expect(auth.calls, 1);
    expect(find.text('Incorrect current password. Try again.'), findsOneWidget);
  });
}
