import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:intelligent_consultation_and_case_management_system/core/theme/app_theme.dart';
import 'package:intelligent_consultation_and_case_management_system/providers/auth_provider.dart';
import 'package:intelligent_consultation_and_case_management_system/screens/auth/login_screen.dart';

void main() {
  testWidgets('LoginScreen renders welcome message and role buttons', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Lecturer'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
  });
}
