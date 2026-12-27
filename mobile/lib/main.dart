import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'services/app_link_service.dart';
import 'services/session_controller.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/invite_join_screen.dart';
import 'ui/screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.init();
  await initializeDateFormatting('id_ID');
  runApp(const BarangKuApp());
}

class BarangKuApp extends StatefulWidget {
  const BarangKuApp({super.key});

  @override
  State<BarangKuApp> createState() => _BarangKuAppState();
}

class _BarangKuAppState extends State<BarangKuApp> {
  final _navKey = GlobalKey<NavigatorState>();
  final _session = SessionController();
  final _links = AppLinkService();

  @override
  void initState() {
    super.initState();
    _session.init();
    _links.start((kode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navKey.currentState?.push(
          MaterialPageRoute(builder: (_) => InviteJoinScreen(kode: kode)),
        );
      });
    });
  }

  @override
  void dispose() {
    _links.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _session,
      child: MaterialApp(
        title: 'BarangKu',
        debugShowCheckedModeBanner: true,
        navigatorKey: _navKey,
        theme: AppTheme.light,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          final mq = MediaQuery.of(context);
          // Di layar lebar (Chrome/Windows), jaga proporsi mobile tetap rapi di tengah
          if (mq.size.width <= 540) return child;
          return ColoredBox(
            color: const Color(0xFFF3ECE0),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: MediaQuery(
                  data: mq.copyWith(size: Size(430, mq.size.height)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.10),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (!session.initialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return session.isLoggedIn ? const HomeScreen() : const LoginScreen();
  }
}
