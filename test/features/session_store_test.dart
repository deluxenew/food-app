import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';

AuthUser _user() => AuthUser(
      id: 'user-1',
      name: 'Владелец',
      email: 'owner@demo.local',
      role: UserRole.tenantOwner,
      tenantSlug: 'demo-shaurma',
      hasPassword: true,
    );

void main() {
  group('SessionStore', () {
    test('bootstrap без сохранённой сессии → guest', () async {
      final store = SessionStore(MemorySecureStore());
      await store.bootstrap();
      expect(store.user, isNull);
      expect(store.accessToken, isNull);
    });

    test('save → bootstrap восстанавливает сессию', () async {
      final secure = MemorySecureStore();
      await SessionStore(secure)
          .save(accessToken: 'access-1', refreshToken: 'refresh-1', user: _user());

      final restored = SessionStore(secure);
      await restored.bootstrap();
      expect(restored.user?.email, 'owner@demo.local');
      expect(restored.user?.role, UserRole.tenantOwner);
      expect(restored.accessToken, 'access-1');
      expect(restored.refreshToken, 'refresh-1');
    });

    test('updateTokens ротирует access, refresh-null оставляет прежний', () async {
      final store = SessionStore(MemorySecureStore());
      await store.save(
        accessToken: 'access-1',
        refreshToken: 'refresh-1',
        user: _user(),
      );
      await store.updateTokens(accessToken: 'access-2');
      expect(store.accessToken, 'access-2');
      expect(store.refreshToken, 'refresh-1');

      await store.updateTokens(refreshToken: 'refresh-2');
      expect(store.refreshToken, 'refresh-2');
    });

    test('clear гасит сессию и storage', () async {
      final secure = MemorySecureStore();
      final store = SessionStore(secure);
      await store.save(accessToken: 'a', user: _user());
      await store.clear();
      expect(store.user, isNull);
      expect(await secure.read('session.access_token'), isNull);
    });
  });
}