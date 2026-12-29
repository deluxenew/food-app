import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../../features/tenant/presentation/tenant_controller.dart';
import '../../data/auth_repository.dart';
import '../../domain/role_login_routes.dart';
import '../../domain/user_role.dart';
import '../session_controller.dart';

/// Заголовок выделенного экрана входа (роль задаёт backend `expectedRole`).
/// PLATFORM (SUPER_ADMIN) — не экран входа в app (платформа только в web),
/// поэтому в `roleLoginRoutes` его нет; wildcards ниже — защитные.
String _roleTitle(AppLocalizations l10n, UserRole role) => switch (role) {
      UserRole.tenantOwner => l10n.roleLoginTenantOwnerTitle,
      UserRole.manager => l10n.roleLoginManagerTitle,
      UserRole.staff => l10n.roleLoginStaffTitle,
      UserRole.courier => l10n.roleLoginCourierTitle,
      UserRole.customer => l10n.roleLoginCustomerTitle,
      _ => l10n.loginTitle,
    };

String _roleSubtitle(AppLocalizations l10n, UserRole role) => switch (role) {
      UserRole.tenantOwner => l10n.roleLoginTenantOwnerSubtitle,
      UserRole.manager => l10n.roleLoginManagerSubtitle,
      UserRole.staff => l10n.roleLoginStaffSubtitle,
      UserRole.courier => l10n.roleLoginCourierSubtitle,
      UserRole.customer => l10n.roleLoginCustomerSubtitle,
      _ => l10n.loginTitle,
    };

/// Вход: пароль (email ИЛИ телефон — backend принимает ровно одно поле)
/// или OTP-код (запрос кода → проверка; dev-код показывается, если backend
/// вернул его в ответе).
///
/// С общим маршрутом `/login` работает как прежде; на выделенных маршрутах
/// из [roleLoginRoutes] передаёт `expectedRole` в `POST /auth/login`.
/// OTP остаётся доступен только общему и покупательскому входу:
/// `/auth/otp-verify` не принимает `expectedRole`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.expectedRole});

  /// Ожидаемая роль для этого экрана входа (`expectedRole` в контракте backend).
  final UserRole? expectedRole;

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

  bool get _allowOtp =>
      widget.expectedRole == null || widget.expectedRole == UserRole.customer;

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
          expectedRole: widget.expectedRole,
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

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.replace('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final role = widget.expectedRole;
    final title = role == null ? l10n.loginTitle : _roleTitle(l10n, role);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        // Выделенный экран, открытый напрямую (deep-link), не должен быть тупиком.
        leading: role == null
            ? null
            : IconButton(
                tooltip: l10n.roleLoginBackLabel,
                icon: const Icon(Icons.arrow_back),
                onPressed: _back,
              ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (role != null) ...<Widget>[
                    Text(
                      _roleSubtitle(l10n, role),
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_allowOtp) ...<Widget>[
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
                  ],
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
                  // Ссылки на 6 выделенных экранов — только под формой общего входа,
                  // чтобы порядок полей и кнопки «Войти» не менялся.
                  if (role == null) ...<Widget>[
                    const SizedBox(height: 16),
                    Text(
                      l10n.roleLoginLinksTitle,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final MapEntry<String, UserRole> entry
                        in roleLoginRoutes.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => context.push(entry.key),
                          child: Text(_roleTitle(l10n, entry.value)),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
