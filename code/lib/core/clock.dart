import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fonte do "agora". Existe para os testes poderem fixar o horário.
typedef Clock = DateTime Function();

final clockProvider = Provider<Clock>((ref) => DateTime.now);
