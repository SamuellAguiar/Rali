import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/pages/admin_bookings_page.dart';
import '../../features/admin/presentation/pages/admin_courts_page.dart';
import '../../features/admin/presentation/pages/admin_day_page.dart';
import '../../features/admin/presentation/pages/admin_login_page.dart';
import '../../features/admin/presentation/pages/admin_signup_page.dart';
import '../../features/admin/presentation/widgets/admin_shell.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/booking/presentation/pages/booking_lookup_page.dart';
import '../../features/booking/presentation/pages/home_page.dart';
import '../../features/booking/presentation/pages/ticket_page.dart';
import '../../features/booking/presentation/widgets/client_shell.dart';
import '../../features/venue/presentation/pages/venues_page.dart';
import '../../features/venue/presentation/widgets/venue_scope.dart';

abstract final class AppRoutes {
  /// Escolha do espaço (com um só espaço, segue direto para ele).
  static const venues = '/';

  /// Telas do cliente dentro de um espaço: `/e/arena-ouro/...`.
  static const venueHomePattern = '/e/:venue';
  static const bookingLookupPattern = '/e/:venue/consultar';
  static const ticketPattern = '/e/:venue/reserva/:codigos';

  /// Máximo de códigos num link de ingresso (2 por dia x 7 dias).
  static const maxTicketCodes = 14;

  static const adminLogin = '/admin/login';
  static const adminSignup = '/admin/cadastro';
  static const adminDashboard = '/admin';
  static const adminBookings = '/admin/reservas';
  static const adminCourts = '/admin/quadras';

  static String venueHome(String venueId) => '/e/$venueId';

  static String bookingLookup(String venueId) => '/e/$venueId/consultar';

  /// Ingresso de uma ou mais reservas (códigos separados por vírgula).
  static String ticketFor(String venueId, String codes) =>
      '/e/$venueId/reserva/$codes';

  /// "Minhas reservas" já com o código preenchido.
  static String lookupFor(String venueId, String code) =>
      '${bookingLookup(venueId)}?codigo=$code';
}

/// Rotas públicas (cliente) e privadas (`/admin/**`, exigem login).
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen(isSignedInProvider, (_, _) => refresh.value++);

  return GoRouter(
    initialLocation: AppRoutes.venues,
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = ref.read(isSignedInProvider).value ?? false;
      final location = state.matchedLocation;
      final inAdminArea = location.startsWith(AppRoutes.adminDashboard);
      final atLogin =
          location == AppRoutes.adminLogin || location == AppRoutes.adminSignup;

      if (inAdminArea && !atLogin && !signedIn) return AppRoutes.adminLogin;
      if (atLogin && signedIn) return AppRoutes.adminDashboard;
      return null;
    },
    routes: [
      // Endereço antigo da abertura, que não existe mais.
      GoRoute(path: '/abertura', redirect: (_, _) => AppRoutes.venues),
      GoRoute(
        path: AppRoutes.venues,
        builder: (context, state) => const VenuesPage(),
      ),
      // Cliente, dentro de um espaço (`/e/:venue/...`).
      ShellRoute(
        builder: (context, state, child) => VenueScope(
          venueId: state.pathParameters['venue'] ?? '',
          child: child,
        ),
        routes: [
          ShellRoute(
            builder: (context, state, child) => ClientShell(
              location: state.uri.path,
              venueId: state.pathParameters['venue'] ?? '',
              child: child,
            ),
            routes: [
              GoRoute(
                path: AppRoutes.venueHomePattern,
                builder: (context, state) => const HomePage(),
              ),
              GoRoute(
                path: AppRoutes.bookingLookupPattern,
                builder: (context, state) => BookingLookupPage(
                  key: ValueKey(state.uri.queryParameters['codigo']),
                  initialCode: state.uri.queryParameters['codigo'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.ticketPattern,
            builder: (context, state) => TicketPage(
              codes: (state.pathParameters['codigos'] ?? '')
                  .split(',')
                  .where((c) => c.isNotEmpty)
                  // Cada código é uma leitura no banco, então o link tem limite.
                  .take(AppRoutes.maxTicketCodes)
                  .toList(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.adminLogin,
        builder: (context, state) => const AdminLoginPage(),
      ),
      GoRoute(
        path: AppRoutes.adminSignup,
        builder: (context, state) => const AdminSignupPage(),
      ),
      // Proprietário.
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.adminDashboard,
            builder: (context, state) => const AdminDayPage(),
          ),
          GoRoute(
            path: AppRoutes.adminBookings,
            builder: (context, state) => const AdminBookingsPage(),
          ),
          GoRoute(
            path: AppRoutes.adminCourts,
            builder: (context, state) => const AdminCourtsPage(),
          ),
        ],
      ),
    ],
  );
});
