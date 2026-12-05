import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/rali_colors.dart';
import '../../../../core/app_links.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/sun_switch.dart';
import '../../../../core/ui/surface_style.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../booking/application/booking_providers.dart';
import '../../../booking/domain/booking_failures.dart';
import '../../../booking/domain/court.dart';
import '../../../venue/application/venue_providers.dart';
import '../../../venue/domain/venue.dart';
import '../../application/admin_providers.dart';

/// Quadras: ativar/desativar, editar e cadastrar.
class AdminCourtsPage extends ConsumerWidget {
  const AdminCourtsPage({super.key});

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on BookingFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar. Tente de novo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final courts = ref.watch(allCourtsProvider);
    final repo = ref.watch(adminRepositoryProvider);
    final venue = ref.watch(currentVenueProvider).value;

    final header = <Widget>[
      Semantics(
        header: true,
        child: Text.rich(
          const TextSpan(
            children: [
              TextSpan(text: 'Quadras'),
              TextSpan(
                text: '.',
                style: TextStyle(color: RaliPisos.ouro),
              ),
            ],
          ),
          style: theme.textTheme.headlineLarge,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Desative uma quadra para fechá-la às reservas.',
        style: theme.textTheme.bodyLarge?.copyWith(
          color: RaliColors.textoNoite,
        ),
      ),
      const SizedBox(height: 18),
      if (venue != null)
        _VenueCard(
          venue: venue,
          onCopy: () => _copyLink(context, venue),
          onEdit: () => _editVenue(context, ref, venue),
          onPublish: () => _publish(context, ref),
          onResend: () => _resendEmail(context, ref),
        ),
    ];

    final list = courts.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Text('Não foi possível carregar as quadras.'),
      data: (list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty)
            Container(
              color: RaliColors.ferro2,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nenhuma quadra cadastrada ainda.',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => _run(context, repo.ensureDefaultCourts),
                    child: const Text('Criar as 3 quadras de exemplo'),
                  ),
                ],
              ),
            ),
          for (final court in list) ...[
            _CourtCard(
              court: court,
              onEdit: () => _editCourt(context, ref, court),
              onChanged: (active) => _run(
                context,
                () => repo.setCourtActive(court.id, active: active),
              ),
            ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () => _addCourt(context, ref),
            child: const Text('+ Cadastrar quadra'),
          ),
        ],
      ),
    );

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 440,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(28, 28, 20, 32),
              children: header,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 34, 28, 32),
              children: [MaxWidth(width: 720, child: list)],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
      children: [...header, const SizedBox(height: 18), list],
    );
  }

  /// Publica o espaço: só depois de confirmar o e-mail da conta.
  Future<void> _publish(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(adminRepositoryProvider);
    final auth = ref.read(authRepositoryProvider);
    bool verified;
    try {
      verified = await auth.refreshEmailVerified();
    } on Exception {
      verified = false;
    }
    if (!verified) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Ainda não encontramos a confirmação do e-mail. Abra o link que '
            'enviamos e tente de novo.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await _run(context, () => repo.setVenuePublished(published: true));
    messenger.showSnackBar(
      const SnackBar(content: Text('Espaço publicado. Os clientes já o veem.')),
    );
  }

  Future<void> _resendEmail(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(authRepositoryProvider).sendEmailVerification();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Enviamos o e-mail de confirmação de novo.'),
      ),
    );
  }

  Future<void> _copyLink(BuildContext context, Venue venue) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: AppLinks.venue(venue.id)));
      message = 'Link copiado. Envie para os seus clientes.';
    } on Exception {
      message = 'Não foi possível copiar o link.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editVenue(
    BuildContext context,
    WidgetRef ref,
    Venue venue,
  ) async {
    final repo = ref.read(adminRepositoryProvider);
    final result = await showDialog<({String name, String address})>(
      context: context,
      builder: (_) => _VenueDialog(venue: venue),
    );
    if (result == null || !context.mounted) return;
    await _run(
      context,
      () => repo.updateVenue(name: result.name, address: result.address),
    );
  }

  Future<void> _editCourt(
    BuildContext context,
    WidgetRef ref,
    Court court,
  ) async {
    final repo = ref.read(adminRepositoryProvider);
    final result = await showDialog<({String name, CourtSurface surface})>(
      context: context,
      builder: (_) => _CourtDialog(court: court),
    );
    if (result == null || !context.mounted) return;
    await _run(
      context,
      () => repo.updateCourt(
        court.id,
        name: result.name,
        surface: result.surface,
      ),
    );
  }

  Future<void> _addCourt(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(adminRepositoryProvider);
    final result = await showDialog<({String name, CourtSurface surface})>(
      context: context,
      builder: (_) => const _CourtDialog(),
    );
    if (result == null || !context.mounted) return;
    await _run(
      context,
      () => repo.addCourt(name: result.name, surface: result.surface),
    );
  }
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({
    required this.court,
    required this.onChanged,
    required this.onEdit,
  });

  final Court court;
  final ValueChanged<bool> onChanged;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: court.active ? 1 : 0.55,
      child: Container(
        color: court.surface.color,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    court.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: RaliColors.ferro,
                    ),
                  ),
                  Text(
                    '${court.surface.label} · ${court.active ? 'ativa' : 'desativada'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: RaliColors.ferro,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Editar ${court.title}',
              onPressed: onEdit,
              color: RaliColors.ferro,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: const Icon(Icons.edit_outlined),
            ),
            SunSwitch(
              value: court.active,
              onChanged: onChanged,
              label: '${court.title} ativa',
            ),
          ],
        ),
      ),
    );
  }
}

/// Cadastro (sem [court]) e edição (com [court]) de uma quadra.
class _CourtDialog extends StatefulWidget {
  const _CourtDialog({this.court});

  final Court? court;

  @override
  State<_CourtDialog> createState() => _CourtDialogState();
}

class _CourtDialogState extends State<_CourtDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.court?.name);
  late CourtSurface _surface = widget.court?.surface ?? CourtSurface.rapido;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.court == null ? 'Nova quadra' : 'Editar quadra'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nome da quadra'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe o nome.' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<CourtSurface>(
              initialValue: _surface,
              decoration: const InputDecoration(labelText: 'Piso'),
              items: [
                for (final s in CourtSurface.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (s) => setState(() => _surface = s ?? _surface),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context)
                .pop((name: _name.text.trim(), surface: _surface));
          },
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// O espaço do proprietário: nome, endereço e o link para divulgar.
class _VenueCard extends StatelessWidget {
  const _VenueCard({
    required this.venue,
    required this.onCopy,
    required this.onEdit,
    required this.onPublish,
    required this.onResend,
  });

  final Venue venue;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onPublish;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('meu-espaco'),
      color: RaliColors.ferro2,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Meu espaço',
            style: theme.textTheme.labelMedium?.copyWith(
              color: RaliColors.textoNoite,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(venue.name, style: theme.textTheme.headlineSmall),
          if (venue.address.isNotEmpty)
            Text(
              venue.address,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: RaliColors.textoNoite,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'Link para os clientes',
            style: theme.textTheme.labelMedium?.copyWith(
              color: RaliColors.textoNoite,
            ),
          ),
          SelectableText(
            AppLinks.venue(venue.id),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (!venue.published) ...[
            Container(
              key: const ValueKey('espaco-nao-publicado'),
              color: RaliColors.ferro3,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Seu espaço ainda não aparece para os clientes.',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Confirme o e-mail da sua conta (enviamos um link) e '
                    'depois toque em Publicar.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilledButton(
                        onPressed: onPublish,
                        child: const Text('Publicar espaço'),
                      ),
                      TextButton(
                        onPressed: onResend,
                        child: const Text('Reenviar e-mail'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(onPressed: onCopy, child: const Text('Copiar link')),
              OutlinedButton(
                onPressed: onEdit,
                child: const Text('Editar espaço'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Nome e endereço do espaço.
class _VenueDialog extends StatefulWidget {
  const _VenueDialog({required this.venue});

  final Venue venue;

  @override
  State<_VenueDialog> createState() => _VenueDialogState();
}

class _VenueDialogState extends State<_VenueDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.venue.name);
  late final _address = TextEditingController(text: widget.venue.address);

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar espaço'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              maxLength: VenueRules.maxNameLength,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nome do espaço',
                counterText: '',
              ),
              validator: VenueRules.validateName,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              maxLength: VenueRules.maxAddressLength,
              decoration: const InputDecoration(
                labelText: 'Endereço',
                counterText: '',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context)
                .pop((name: _name.text.trim(), address: _address.text.trim()));
          },
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
