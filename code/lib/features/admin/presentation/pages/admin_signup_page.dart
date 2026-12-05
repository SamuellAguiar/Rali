import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/ui/night_scaffold.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../venue/domain/venue.dart';

/// Cadastro de um novo proprietário: conta (e-mail e senha) e o espaço dele.
/// Ao concluir, o app entra direto na área do proprietário.
class AdminSignupPage extends ConsumerStatefulWidget {
  const AdminSignupPage({super.key});

  @override
  ConsumerState<AdminSignupPage> createState() => _AdminSignupPageState();
}

class _AdminSignupPageState extends ConsumerState<AdminSignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _venueController = TextEditingController();
  final _addressController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _venueController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // O redirecionamento para o painel é feito pelo router ao detectar o login.
      await ref
          .read(authRepositoryProvider)
          .registerOwner(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            venueName: _venueController.text,
            address: _addressController.text,
          );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NightScaffold(
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: RaliWordmark(
            size: 42,
            hour: 14,
            color: RaliColors.giz,
            shade: Color(0x99000000),
          ),
        ),
        const SizedBox(height: 22),
        Builder(
          builder: (context) => Semantics(
            header: true,
            child: Text(
              'Crie o seu espaço.',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Cada proprietário administra só o seu espaço: quadras, '
          'bloqueios e reservas.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: RaliColors.textoNoite,
          ),
        ),
        const SizedBox(height: 22),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _venueController,
                textInputAction: TextInputAction.next,
                maxLength: VenueRules.maxNameLength,
                decoration: const InputDecoration(
                  labelText: 'Nome do espaço',
                  hintText: 'Ex.: Arena Ouro Preto',
                  counterText: '',
                ),
                validator: VenueRules.validateName,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                textInputAction: TextInputAction.next,
                maxLength: VenueRules.maxAddressLength,
                decoration: const InputDecoration(
                  labelText: 'Endereço (opcional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'E-mail'),
                validator: (value) => (value == null || !value.contains('@'))
                    ? 'Informe um e-mail válido.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Senha (mínimo 6 caracteres)',
                ),
                validator: (value) => (value == null || value.length < 6)
                    ? 'Use uma senha com pelo menos 6 caracteres.'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFFF8A80),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Criar meu espaço'),
              ),
              TextButton(
                onPressed: () => context.go(AppRoutes.adminLogin),
                child: const Text('Já tenho conta'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
