import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre um link fora do app (WhatsApp, por exemplo); `false` se não abriu.
typedef UrlOpener = Future<bool> Function(Uri uri);

/// Os testes trocam por um que só registra os links.
final urlOpenerProvider = Provider<UrlOpener>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);
