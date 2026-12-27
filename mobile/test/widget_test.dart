import 'package:barangku/core/app_theme.dart';
import 'package:barangku/main.dart';
import 'package:barangku/services/session_controller.dart';
import 'package:barangku/ui/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('BarangKuApp renders cleanly on wide viewport without stack overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BarangKuApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('LoginScreen renders welcome card and pre-filled demo credentials',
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

    final texts = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((e) => e.controller.text)
        .toList();
    expect(texts, containsAll(['angkasa@email.com', 'barangku123']));
  });
}
