import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  // Links sem `#` (`/e/arena-ouro`): o Hosting já devolve o index.html em
  // qualquer caminho (`rewrites` do firebase.json).
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Banco local (Firebase Emulator Suite), para testar e apresentar sem mexer
  // nos dados reais: `flutter run -d chrome --dart-define=EMULADOR=true`.
  if (const bool.fromEnvironment('EMULADOR')) {
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8085);
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
  }
  // App Check (opcional): compile com
  // `--dart-define=RECAPTCHA_SITE_KEY=<chave v3>` e ative no console.
  const recaptchaSiteKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');
  if (recaptchaSiteKey.isNotEmpty) {
    await FirebaseAppCheck.instance.activate(
      providerWeb: ReCaptchaV3Provider(recaptchaSiteKey),
    );
  }
  await initializeDateFormatting('pt_BR');

  runApp(const ProviderScope(child: TennisBookingApp()));
}
