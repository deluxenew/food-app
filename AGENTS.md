# Инструкции агента (opencode)

Ты — исполнитель в мульти-тенантной SaaS для точек общепита. Этот репозиторий —
Flutter-клиент пары food (Nuxt 4 frontend) / food-backend (NestJS 11). Работай
в этом репозитории; сквозное правило «фича во все части» — корневой
`../AGENTS.md` (backend/frontend/app зеркалят возможность end-to-end).

## Стек и контракты

- Flutter (SDK ^3.11.4, stable 3.41.x), Material 3; UI только на русском:
  ARB `lib/src/core/l10n/app_ru.arb` → `flutter gen-l10n` (`generate: true`).
- Состояние: Riverpod 2.6.1 (`StateNotifier` + providers, БЕЗ codegen).
  Навигация: go_router 17.5 с guard-редиректами по ролям/сессии.
- Сеть: dio 5.11 (`lib/src/core/network/api_client.dart`) — конверт `{data}`,
  ошибки `{error:{code,message,details,requestId}}`; заголовки `X-Request-ID`,
  `X-Requested-With: XMLHttpRequest`, `X-Tenant-Slug`, `Authorization: Bearer`;
  silent refresh с in-flight lock на 401; одноразовый повтор идемпотентных GET
  при 408/502/503/504.
- Деньги: внутри — целые копейки (`…Kopecks`/`…Cents`); показ через
  `Money.format` (ru). Гостевые заказы — `customerAccessToken` + `?token=`;
  чекаут — `Idempotency-Key` (UUID на попытку, `lib/src/core/utils/uuid.dart`).
- Структура: `lib/src/core/{config,di,l10n,network,presentation,storage,theme,utils}`,
  `lib/src/features/<feature>/{data,domain,presentation/screens}`,
  `lib/src/router` (app_router, app_shell), `lib/src/widgets`.
- Зависимости: dio, go_router, flutter_riverpod, cached_network_image,
  flutter_secure_storage, shared_preferences, connectivity_plus, intl,
  file_picker 13 (статический API `FilePicker.pickFiles`, не `FilePicker.platform`).
  Только бесплатные open-source; `pubspec.lock` коммитить. Секреты не коммитить.

## Жёсткие правила

1. Перед началом: `git status` + `git log -5`; предыдущая задача завершена и
   закоммичена. Не откатывай чужие незакоммиченные изменения.
2. Только объём текущей задачи. Никакого scope creep (объём фичи по корневому
   `../AGENTS.md` — не scope creep; здесь — часть этого объёма в этом репо).
3. ГЕЙТЫ: `flutter gen-l10n` (после правок ARB) → `flutter analyze` (0 issues)
   → `flutter test` (все зелёные). Красные гейты = задача НЕ закрыта.
   CI (T13): `.github/workflows/ci.yml` — ubuntu, `subosito/flutter-action`
   (flutter 3.41.6 / Dart 3.11.4 — под `sdk: ^3.11.4` в pubspec), кэш pub,
   шаги `pub get` → `gen-l10n` → `analyze` (0 issues) → `test`. Точное число
   тестов на момент T13: **241**. ВНИМАНИЕ: пуш workflow-файлов требует scope
   `workflow` у токена (`gh auth refresh -s workflow`) — до этого гейты
   прогоняются локально, файл workflow живёт локально; после push проверяй,
   что origin обновился.
4. Никакого codegen (freezed/build_runner/json_serializable) — модели пишут
   руками (`fromJson`/`toJson` в domain); строгая типизация, null-safety.
5. UI-тексты только через `AppLocalizations` (ARB) — не хардкодь строки в
   экранах; тема — модуль `core/theme` (системная/светлая/тёмная, персист);
   a11y (лейблы, semantics).
6. Навигация: `push`/`replace`, а не `go` (исключение — вклад нижней навигации):
   никаких тупиков без кнопки назад.
7. Тесты: репозитории/контроллеры — юнит-тесты с рукописным
   `FakeHttpClientAdapter` (`test/fakes/fake_http_adapter.dart`); виджеты —
   flutter_test. Новый эндпоинт/поле — добавляй тест.
8. Конфиг через `--dart-define` (`API_BASE_URL`, `DEFAULT_TENANT_SLUG`);
   секреты — только в env/secure storage, не в репозитории. Репо ПУБЛИЧНЫЙ:
   JWT-секреты, демо-пароли реальных инсталляций, API-ключи в код/коммиты не
   класть даже временно; `.env`/`*.p12`/`keystore` — только в `.gitignore`.
9. Проверки реально запускай, вывод приложи честно; недоступная инфраструктура —
   «не проверено». Нативный UI агентом не кликается — сборка + запуск exe,
   подтверждение визуальное (пользователем).
10. Paths/сигнатуры расходятся с фактом — изучи код, адаптируйся, отрази в отчёте.
    Невыполнимый пункт — не выдумывай: зафиксируй и предложи минимальную альтернативу.
11. Один задача-коммит (conventional commits); репозиторий `deluxenew/food-app`
    (PUBLIC — репозиторий открыт всем: секреты, токены и ключи тут видеят сразу;
    перед коммитом проверяй `git status`/diff на отсутствие `.env`-данных),
    ветка master; автор Deluxenew <deluxenew@ya.ru>.

## Запуск и сборка

- Dev-контур: backend localhost:4000 (`../start.ps1`).
- Web: `flutter run -d web-server --web-port 8085
  --dart-define=API_BASE_URL=http://localhost:4000/api/v1`.
- Native Windows: `flutter build windows --release --dart-define=API_BASE_URL=…`;
  сначала убей процесс `food_app` (лок exe); exe —
  `build\windows\x64\runner\Release\food_app.exe`.

## Шаблон отчёта

1) Файлы. 2) Решения/отклонения с причинами. 3) Вывод каждой команды гейтов.
4) Статус push в origin. 5) Что НЕ проверено и почему. 6) Какие docs обновлены.