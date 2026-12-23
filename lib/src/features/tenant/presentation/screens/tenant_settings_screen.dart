import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../tenant/presentation/tenant_controller.dart';

/// Настройки точки (TENANT_OWNER/MANAGER): логотип — загрузка изображения
/// (POST /tenant/files/upload?category=logo) или ручной URL, сохранение через
/// PATCH /tenant/settings {logoUrl}; пустое поле — удаление логотипа.
class TenantSettingsScreen extends ConsumerStatefulWidget {
  const TenantSettingsScreen({super.key});

  @override
  ConsumerState<TenantSettingsScreen> createState() =>
      _TenantSettingsScreenState();
}

class _TenantSettingsScreenState extends ConsumerState<TenantSettingsScreen> {
  late final TextEditingController _urlController;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: ref.read(tenantControllerProvider).tenant?.branding.logoUrl ?? '',
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    final picked = await FilePicker.pickFiles(type: FileType.image);
    if (picked.isEmpty) {
      return; // выбор отменён
    }
    final file = picked.first;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final url = await ref
          .read(tenantSettingsRepositoryProvider)
          .uploadLogo(filename: file.name, bytes: bytes);
      _urlController.text = url;
    } catch (error) {
      if (mounted) {
        setState(() => _error = ApiError.from(error).message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _save() async {
    final slug = ref.read(tenantControllerProvider).tenant?.slug;
    final trimmed = _urlController.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(tenantSettingsRepositoryProvider)
          .updateLogoUrl(trimmed.isEmpty ? null : trimmed);
      if (slug != null) {
        // Перечитать витрину, чтобы шапка с логотипом обновилась сразу.
        try {
          await ref.read(tenantControllerProvider.notifier).selectBySlug(slug);
        } catch (_) {
          // Перечитывание не критично: логотип уже сохранён на backend.
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).logoSavedMessage)),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = ApiError.from(error).message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final logoUrl = ref.watch(tenantControllerProvider).tenant?.branding.logoUrl;
    final typed = _urlController.text.trim();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tenantSettingsTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(l10n.logoSectionTitle,
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    _LogoPreview(
                      // Живое превью: печатаемый URL важнее сохранённого.
                      url: typed.isEmpty ? logoUrl : typed,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _urlController,
                      decoration: InputDecoration(
                        labelText: l10n.logoUrlLabel,
                        hintText: 'https://…',
                        helperText: l10n.logoUrlHint,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _upload,
                      icon: const Icon(Icons.upload),
                      label: Text(l10n.logoUploadButton),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(_error!,
                          style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.logoSaveButton),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Превью логотипа: картинка (кэш) либо заглушка-иконка.
class _LogoPreview extends StatelessWidget {
  const _LogoPreview({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.image_outlined, size: 48);
    final url = this.url;
    if (url == null || url.isEmpty) {
      return Container(
        height: 96,
        width: 96,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: fallback,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: url,
        height: 96,
        width: 96,
        fit: BoxFit.contain,
        placeholder: (_, _) => Container(
          height: 96,
          width: 96,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        errorWidget: (_, _, _) =>
            Container(
              height: 96,
              width: 96,
              alignment: Alignment.center,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: fallback,
            ),
      ),
    );
  }
}