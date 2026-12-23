import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../../features/tenant/presentation/tenant_controller.dart';
import '../../data/auth_repository.dart';
import '../session_controller.dart';

/// Вход: пароль (email ИЛИ телефон — backend принимает ровно одно поле)
/// или OTP-код (запрос кода → проверка; dev-код показывается, если backend
/// вернул его в ответе).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  bool _otpMode = false;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;
  OtpRequestResult? _otpSent;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String? get _currentTenantSlug =>
      ref.read(tenantControllerProvider).tenant?.slug;

  bool get _identifierLooksLikeEmail =>
      _identifierController.text.contains('@');

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      setState(() => _error = l10n.requiredFieldsError);
      return;
    }
    if (!_otpMode && _passwordController.text.isEmpty) {
      setState(() => _error = l10n.requiredFieldsError);
      return;
    }
    if (_otpMode && _otpSent != null && _codeController.text.trim().isEmpty) {
      setState(() => _error = l10n.requiredFieldsError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionControllerProvider.notifier);
      if (_otpMode) {
        if (_otpSent == null) {
          final result = await ref.read(authRepositoryProvider).otpRequest(
                identifier,
                tenantSlug: _currentTenantSlug,
                email: _identifierLooksLikeEmail ? identifier : null,
              );
          setState(() => _otpSent = result);
          return;
        }
        await session.verifyOtp(
          identifier,
          _codeController.text.trim(),
          tenantSlug: _currentTenantSlug,
          email: _identifierLooksLikeEmail ? identifier : null,
        );
      } else {
        final isEmail = _identifierLooksLikeEmail;
        await session.login(
          email: isEmail ? identifier : null,
          phone: isEmail ? null : identifier,
          password: _passwordController.text,
        );
      }
      // Навигация: guard-редирект router refresh по смене сессии.
    } on Object catch (error) {
      setState(() => _error = ApiError.from(error).message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _switchMode(bool otpMode) {
    setState(() {
      _otpMode = otpMode;
      _error = null;
      _otpSent = null;
      _codeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.loginTitle, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 24),
                  SegmentedButton<bool>(
                    segments: <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: false,
                        label: Text(l10n.passwordLoginTab),
                        icon: const Icon(Icons.password),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text(l10n.otpLoginTab),
                        icon: const Icon(Icons.sms),
                      ),
                    ],
                    selected: <bool>{_otpMode},
                    onSelectionChanged: _busy ? null : (selection) {
                      _switchMode(selection.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _identifierController,
                    enabled: !_busy && (_otpSent == null),
                    keyboardType: _identifierLooksLikeEmail
                        ? TextInputType.emailAddress
                        : TextInputType.phone,
                    autofillHints: const <String>[AutofillHints.username],
                    decoration: InputDecoration(
                      labelText: l10n.identifierLabel,
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!_otpMode)
                    TextField(
                      controller: _passwordController,
                      enabled: !_busy,
                      obscureText: _obscurePassword,
                      autofillHints: const <String>[AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: l10n.passwordLabel,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                  if (_otpMode && _otpSent != null) ...<Widget>[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _codeController,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.otpCodeLabel,
                        prefixIcon: const Icon(Icons.pin_outlined),
                      ),
                    ),
                    if (_otpSent!.code != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        l10n.otpDevCodeHint(_otpSent!.code!),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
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
                        : Text(
                            _otpMode && _otpSent == null
                                ? l10n.sendCodeButton
                                : l10n.loginButton,
                          ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(l10n.noAccountQuestion),
                      TextButton(
                        onPressed: _busy ? null : () => context.push('/register'),
                        child: Text(l10n.registerLink),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => context.push('/customer-register'),
                        child: Text(l10n.customerRegisterLink),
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