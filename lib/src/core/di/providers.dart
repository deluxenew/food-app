import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/session_store.dart';
import '../../features/cart/data/cart_repository.dart';
import '../../features/delivery/data/courier_repository.dart';
import '../../features/menu/data/menu_repository.dart';
import '../../features/orders/data/order_tokens_store.dart';
import '../../features/orders/data/orders_repository.dart';
import '../../features/orders/data/saved_orders_store.dart';
import '../../features/tenant/data/my_tenants_repository.dart';
import '../../features/tenant/data/tenant_directory_repository.dart';
import '../../features/tenant/data/tenant_repository.dart';
import '../../features/tenant/data/tenant_settings_repository.dart';
import '../network/api_client.dart';
import '../network/tenant_context.dart';
import '../storage/prefs_store.dart';
import '../storage/secure_key_value_store.dart';

/// DI-граф приложения. Секреты — только через secure store;
/// prefsProvider переопределяется в main (SharedPreferences асинхронны).

final secureStoreProvider = Provider<SecureKeyValueStore>((ref) {
  return FlutterSecureStore();
});

/// PrefsStore: overrideWithValue в main() после getInstance().
final prefsProvider = Provider<PrefsStore>((ref) {
  throw UnimplementedError('prefsProvider должен быть переопределён в main()');
});

final sessionStoreProvider = Provider<SessionStore>((ref) {
  return SessionStore(ref.watch(secureStoreProvider));
});

final tenantContextProvider = Provider<TenantContext>((ref) {
  return TenantContext();
});

/// ApiClient: onSessionExpired навешивается в FoodApp.initState
/// (presentation-слой), чтобы core не зависел от фич.
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    session: ref.watch(sessionStoreProvider),
    tenant: ref.watch(tenantContextProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(sessionStoreProvider),
  );
});

final tenantRepositoryProvider = Provider<TenantRepository>((ref) {
  return TenantRepository(ref.watch(apiClientProvider));
});

final myTenantsRepositoryProvider = Provider<MyTenantsRepository>((ref) {
  return MyTenantsRepository(ref.watch(apiClientProvider));
});

final tenantDirectoryRepositoryProvider =
    Provider<TenantDirectoryRepository>((ref) {
  return TenantDirectoryRepository(ref.watch(apiClientProvider));
});

final tenantSettingsRepositoryProvider = Provider<TenantSettingsRepository>((ref) {
  return TenantSettingsRepository(ref.watch(apiClientProvider));
});

final menuRepositoryProvider = Provider<MenuRepository>((ref) {
  return MenuRepository(ref.watch(apiClientProvider));
});

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return CartRepository(ref.watch(prefsProvider));
});

final orderTokensStoreProvider = Provider<OrderTokensStore>((ref) {
  return OrderTokensStore(ref.watch(prefsProvider));
});

final savedOrdersStoreProvider = Provider<SavedOrdersStore>((ref) {
  return SavedOrdersStore(ref.watch(prefsProvider));
});

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return OrdersRepository(
    ref.watch(apiClientProvider),
    ref.watch(orderTokensStoreProvider),
  );
});

final courierRepositoryProvider = Provider<CourierRepository>((ref) {
  return CourierRepository(ref.watch(apiClientProvider));
});