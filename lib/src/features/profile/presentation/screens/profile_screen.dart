import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/network/api_error.dart';
import '../../../auth/domain/user_role.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../../../../core/presentation/theme_controller.dart';

/// Профиль: пользователь, роль, точка, режим темы, вход персонала,
/// смена пароля, выход. Гость — подсказка + кнопка входа.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await ref.read(sessionControllerProvider.notifier).logout();
      ref.read(tenantControllerProvider.notifier).clear();
      if (mounted) {
        context.go('/tenant-pick');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _changePassword() async {
    final l10n = AppLocalizations.of(context);
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? errorText;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.changePasswordTitle),
          content: Form(
            key: formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  controller: currentController,
                  obscureText: true,
                  decoration: InputDecoration(labelText: l10n.currentPasswordLabel),
                  validator: (value) =>
                      (value == null || value.isEmpty) ? l10n.requiredFieldsError : null,
                ),
                TextFormField(
                  controller: newController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: l10n.newPasswordLabel,
                    helperText: l10n.passwordMinHint,
                  ),
                  validator: (value) =>
                      (value == null || value.length < 8) ? l10n.passwordMinHint : null,
                ),
                if (errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(errorText!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancelButton),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                try {
                  await ref.read(sessionControllerProvider.notifier).changePassword(
                        currentPassword: currentController.text,
                        newPassword: newController.text,
                      );
                  if (!dialogContext.mounted) {
                    return;
                  }
                  Navigator.of(dialogContext).pop(true);
                } catch (error) {
                  if (!dialogContext.mounted) {
                    return;
                  }
                  setDialogState(() => errorText = ApiError.from(error).message);
                }
              },
              child: Text(l10n.changePasswordButton),
            ),
          ],
        ),
      ),
    );
    currentController.dispose();
    newController.dispose();
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.passwordChangedMessage)));
    }
  }

  String _roleLabel(AppLocalizations l10n, UserRole role) {
    switch (role) {
      case UserRole.superAdmin:
        return l10n.profileRolePlatform;
      case UserRole.courier:
        return l10n.profileRoleCourier;
      case UserRole.tenantOwner:
      case UserRole.manager:
      case UserRole.staff:
        return l10n.profileRoleStaff;
      case UserRole.customer:
        return l10n.profileRoleCustomer;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);
    final tenant = ref.watch(tenantControllerProvider).tenant;
    final themeMode = ref.watch(themeControllerProvider);

    if (session.isGuest) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.person_outline, size: 56, color: theme.colorScheme.outline),
              const SizedBox(height: 12),
              Text(l10n.guestHint,
                  textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push('/login'),
                child: Text(l10n.loginButton),
              ),
              TextButton(
                onPressed: () => context.push('/customer-register'),
                child: Text(l10n.customerRegisterLink),
              ),
              if (tenant != null) ...<Widget>[
                const SizedBox(height: 4),
                // Гость тоже может сменить витрину (зеркало авторизованных).
                TextButton(
                  onPressed: () => context.push('/tenant-pick'),
                  child: Text(l10n.changeTenantButton),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final user = session.user!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              ),
            ),
            title: Text(user.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(user.email.isNotEmpty ? user.email : (user.phone ?? '')),
                Text(_roleLabel(l10n, user.role), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(l10n.profileTenantLabel),
            subtitle: Text(tenant?.name ?? user.tenantSlug ?? '—'),
            trailing: TextButton(
              onPressed: () {
                ref.read(tenantControllerProvider.notifier).clear();
                context.push('/tenant-pick');
              },
              child: Text(l10n.changeTenantButton),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (session.isStaff)
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long),
              title: Text(l10n.staffOrdersTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/staff/orders'),
            ),
          ),
        if (session.canManageTenant)
          Card(
            child: ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.tenantSettingsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/tenant/settings'),
            ),
          ),
        if (session.isPlatformAdmin)
          Card(
            child: ListTile(
              leading: const Icon(Icons.admin_panel_settings),
              title: Text(l10n.platformEntryButton),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/platform'),
            ),
          ),
        if (session.isCourier)
          Card(
            child: ListTile(
              leading: const Icon(Icons.delivery_dining),
              title: Text(l10n.courierEntryButton),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/courier'),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.history),
            title: Text(l10n.myOrdersTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my-orders'),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(l10n.themeSectionTitle, style: theme.textTheme.titleSmall),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: <ButtonSegment<ThemeMode>>[
            ButtonSegment<ThemeMode>(
              value: ThemeMode.system,
              label: Text(l10n.themeSystem),
              icon: const Icon(Icons.brightness_auto),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.light,
              label: Text(l10n.themeLight),
              icon: const Icon(Icons.light_mode),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.dark,
              label: Text(l10n.themeDark),
              icon: const Icon(Icons.dark_mode),
            ),
          ],
          selected: <ThemeMode>{themeMode},
          onSelectionChanged: (selection) =>
              ref.read(themeControllerProvider.notifier).set(selection.first),
        ),
        const SizedBox(height: 16),
        if (user.hasPassword)
          Card(
            child: ListTile(
              leading: const Icon(Icons.password),
              title: Text(l10n.changePasswordTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: _changePassword,
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _logout,
          icon: const Icon(Icons.logout),
          label: Text(l10n.logoutButton),
          style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
        ),
      ],
    );
  }
}