import 'package:bim_app/screens/forgot_password_screen.dart';
import 'package:bim_app/screens/login_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.instance.init(prefs);
    await UserData.instance.init(prefs);
  });

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: screen));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('login screen links to forgot password with the email filled in', (tester) async {
    await show(tester, const LoginScreen());
    await tester.enterText(find.byType(TextFormField).first, 'aina@example.com');
    await tester.tap(find.text('Forgot password?'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('No problem!'), findsOneWidget);
    expect(find.text('aina@example.com'), findsOneWidget);

    // Creating an account has no "forgot" link.
    Navigator.of(tester.element(find.text('No problem!'))).pop();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('New here? Create an account'));
    await tester.pump();
    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('forgot password checks the email, and explains when offline', (tester) async {
    await show(tester, const ForgotPasswordScreen());
    await tester.tap(find.text('Send code'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'aina@example.com');
    await tester.tap(find.text('Send code'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // No Supabase in tests: a friendly message, not a crash.
    expect(find.textContaining('Could not connect'), findsOneWidget);
    expect(find.text('Code from the email'), findsNothing);
  });
}
