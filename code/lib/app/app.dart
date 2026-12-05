import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/booking/presentation/widgets/intro_overlay.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class TennisBookingApp extends ConsumerWidget {
  const TennisBookingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Rali - Quadras de tênis',
      debugShowCheckedModeBanner: false,
      // O AdminShell usa AppTheme.noite().
      theme: AppTheme.dia(),
      routerConfig: ref.watch(appRouterProvider),
      // Abertura com o sol percorrendo a quadra, só ao abrir o app.
      builder: (context, child) => IntroGate(child: child ?? const SizedBox()),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
