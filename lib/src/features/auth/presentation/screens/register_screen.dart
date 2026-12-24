import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/utils/slug.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../session_controller.dart';

/// Регистрация staff-владельца: аккаунт + новая точка общепита
/// (POST /auth/register, вложенный tenant:{slug,name}).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _shopNameController = TextEditingController();
  final _slugController = TextEditingController();

  bool _slugTouched = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _shopNameController.dispose();
    _slugController.dispose();
    super.dispose();
  }

  void _onShopNameChanged(String value) {
    if (!_slugTouched) {
      _slugController.text = slugify(value);
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final shopName = _shopNameController.text.trim();
    final tenantSlug = _slugController.text.trim().isNotEmpty
        ? _slugController.text.trim()
        : slugify(shopName);

    if (name.isEmpty ||
        email.isEmpty ||
        password.length < 8 ||
        shopName.isEmpty ||
        tenantSlug.isEmpty) {
      setState(() => _error = l10n.requiredFieldsError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).register(
            email: email,
            password: password,
            name: name,
            tenantSlug: tenantSlug,
          );
      // Новая точка известна — выбираем её и ведём на витрину.
      try {
        await ref.read(tenantControllerProvider.notifier).selectBySlug(tenantSlug);
      } catch (_) {
        // Точка не подтянулась — экран выбора/ручной ввод.
      }
      if (mounted) {
        context.go('/home');
      }
    } on Object catch (error) {
      setState(() => _error = ApiError.from(error).message);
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.registerShopTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.registerShopHint, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nameController,
                    enabled: !_busy,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.nameLabel,
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.emailLabel,
                      prefixIcon: const Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordController,
                    enabled: !_busy,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.passwordLabel,
                      helperText: l10n.passwordMinHint,
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _shopNameController,
                    enabled: !_busy,
                    textInputAction: TextInputAction.next,
                    onChanged: _onShopNameChanged,
                    decoration: InputDecoration(
                      labelText: l10n.shopNameLabel,
                      prefixIcon: const Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _slugController,
                    enabled: !_busy,
                    onChanged: (_) => _slugTouched = true,
                    decoration: InputDecoration(
                      labelText: l10n.shopSlugLabel,
                      helperText: l10n.shopSlugHint,
                      prefixIcon: const Icon(Icons.link),
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.createShopButton),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(l10n.haveAccountQuestion),
                      TextButton(
                        onPressed: _busy ? null : () => context.push('/login'),
                        child: Text(l10n.loginLink),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}