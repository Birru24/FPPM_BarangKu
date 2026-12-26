import 'package:barangku/core/app_theme.dart';
import 'package:barangku/services/session_controller.dart';
import 'package:barangku/ui/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('LoginScreen renders welcome card, fields, and demo fill button',
      (WidgetTester tester) async {
    final session = SessionController();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Halo lagi!'), findsOneWidget);
    expect(find.text('Masuk ke BarangKu'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Isi demo'), findsOneWidget);

    await tester.tap(find.text('Isi demo'));
    await tester.pump();

    final texts = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((e) => e.controller.text)
        .toList();
    expect(texts, containsAll(['angkasa@email.com', 'barangku123']));
  });
}
