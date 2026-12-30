import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../session_controller.dart';

/// Регистрация клиента витрины: POST /auth/customer-register?tenant=slug
/// (роль CUSTOMER + карточка клиента в точке; 409 при занятом email/phone).
class CustomerRegisterScreen extends ConsumerStatefulWidget {
  const CustomerRegisterScreen({super.key});

  @override
  ConsumerState<CustomerRegisterScreen> createState() =>
      _CustomerRegisterScreenState();
}

class _CustomerRegisterScreenState extends ConsumerState<CustomerRegisterScreen> {
  final _tenantController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final slug = ref.read(tenantControllerProvider).tenant?.slug;
    if (slug != null && slug.isNotEmpty) {
      _tenantController.text = slug;
    }
  }

  @override
  void dispose() {
    _tenantController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final tenantSlug = _tenantController.text.trim();
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    if (tenantSlug.isEmpty ||
        name.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.length < 8) {
      setState(() => _error = l10n.requiredFieldsError);
      return;
    }
    // Backend требует телефон: ^\+?[0-9]{10,15}$ (customerRegisterSchema).
    if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(phone)) {
      setState(() => _error = l10n.phoneFormatError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).registerCustomer(
            name: name,
            email: email,
            phone: phone,
            password: password,
            tenantSlug: tenantSlug,
          );
      // Точка регистрации известна — выбираем и ведём на витрину.
      try {
        await ref.read(tenantControllerProvider.notifier).selectBySlug(tenantSlug);
      } catch (_) {
        // Точка не подтянулась — экран выбора.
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
    final tenantName = ref.watch(tenantControllerProvider).tenant?.name;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.customerRegisterTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (tenantName != null)
                    Text(
                      l10n.customerRegisterTenant(tenantName),
                      style: theme.textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _tenantController,
                    enabled: !_busy,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.tenantSlugLabel,
                      helperText: l10n.tenantSlugHint,
                      prefixIcon: const Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                    controller: _phoneController,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.phoneLabel,
                      prefixIcon: const Icon(Icons.phone_outlined),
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
                        : Text(l10n.registerLink),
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