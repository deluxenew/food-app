# food_app — Flutter-клиент мульти-тенантной платформы шавармы

Кроссплатформенный клиент (мобильные/планшеты, десктоп, web) для
мульти-тенантной платформы шавармы. Зеркалит публичную поверхность
Nuxt-фронта (`frontend/`) и контракт API бэкенда (`backend/`): витрина
с модификаторами, корзина, гостевой и авторизованный чекаут, трекинг
заказов, управление заказами персоналом точки, вход паролем и OTP.

Язык UI — русский (ARB → `flutter gen-l10n`, Material 3, брендинг точки
из `settings.colors.primary`).

## Возможности (MVP)

- **Витрина**: выбор точки по slug (+ недавние витрины), категории меню,
  поиск, карточка товара с группами модификаторов и заметкой к позиции.
- **Корзина**: персист per-tenant (`cart.<slug>`), слияние позиций по
  товар + модификаторы + заметка.
- **Чекаут**: самовывоз/доставка, предупреждение о минимальной сумме,
  `Idempotency-Key` (UUID на попытку, повтор без дублей); гостевые заказы
  без аккаунта — `customerAccessToken` сохраняется per-order.
- **Трекинг заказа**: статус, обновление, отмена гостем (с причиной),
  оценка 1–5 звёзд. «Мои заказы» — локальный список заказов с устройства
  (клиентского эндпоинта списка нет).
- **Персонал точки**: очередь заказов (фильтр статуса, серверная пагинация),
  кнопка «Далее» по transition-машине
  `CREATED → CONFIRMED → COOKING → READY → (DELIVERING) → COMPLETED`,
  отмена с оптимистичной блокировкой (`version`; 409 → баннер конфликта).
- **Аутентификация**: пароль и OTP-код, регистрация персонала и клиента,
  сессия в secure storage (Keychain/Keystore/Credential Manager),
  silent refresh с ротацией (Set-Cookie + легаси-тело `{refreshToken}`).
- **Профиль**: роль, точка, тема (системная/светлая/тёмная, персист),
  смена пароля, выход.
- **Offline**: баннер подключения (connectivity_plus), одноразовый повтор
  идемпотентных GET при 408/502/503/504.

## Вне scope MVP (честно)

- Загрузка аватара (нужен `image_picker` — не в зависимостях).
- Панель платформы (SUPER_ADMIN): полноценный кабинет — только в веб-клиенте
  (`/platform/login`); в приложении маршрут `/platform` показывает экран
  «доступно в браузере» с кнопкой запуска (url_launcher). Кабинет курьера
  (COURIER) — полноценный экран (лента заданий, статусы, заработок).
- Промокоды: публичный `POST /orders` promoCode не принимает — UI нет.
- Пуш-уведомления, офлайн-режим чтения меню — нет.

## Курьерская подсистема — реестры волн K1–K7 (план)

Канон — backend `docs/courier-system.md` + `docs/api-contract.md` §«Курьерская
подсистема» + `docs/realtime.md` + `docs/courier-env.md` (репозиторий food-backend).
Аддитивно к существующим контрактам. App-зеркала добавляются в каждой волне:

- K1: `POST /courier/register` (заявка + оферта `agreementVersion='v1'`),
  `GET /courier/profile`, `PUT /courier/zone` (полигон), `POST /courier/ready`
  (георазрешение + позиция); tenant: approve/reject/block/unblock, журнал/статистика.
- K2: presence `courier:presence {lat,lon}` (socket `/staff`) + geolocator в приложении
  (готовность смены, geo-молчание → work_ready=false).
- K3: офферы — `GET /courier/offers`, `POST /courier/offers/:id/accept|decline`,
  realtime `delivery:offer`/`delivery:offer_closed`.
- K4: lifecycle — `pickup/depart/arrive/confirm/cancel/incident`, подтверждение
  кодом клиента или отчётом (гео + опц. фото через tenant-files), арбитраж владельца.
- K5: ETA свои формулы (haversine/скорость 5/15/25 км/ч), пуш «3 минуты», прибытие.
- K6/K7: дашборд норм, retention геожурнала.

Текущее состояние app: кабинет курьера — лента заданий/статусы/заработок
(`features/delivery`); realtime и гео в приложении отсутствуют (будут в K2/K3:
dart_io_client + geolocator/flutter_map — бесплатные, проверка совместимости с
Dart ^3.11.4 перед подключением). Ролевой дом COURIER → `/courier` (контракт не меняется).

## Архитектура

```
lib/src/
  core/          config, network (dio-клиент, ApiError, refresh-лок),
                 storage (secure + prefs), l10n, тема, utils (money/slug/uuid)
  features/      feature-first: auth, tenant, menu, cart, orders,
                 profile, platform — внутри domain / data / presentation
  router/        go_router: guard-редиректы по сессии/роли/тенанту, shell
                 с нижней навигацией и бейджем корзины
  widgets/       общие виджеты (product_card, status_chip, error_view, …)
```

- **Состояние**: Riverpod 2.6.1 (`StateNotifier`). Выбран 2.x, а не 3.x:
  Riverpod 3.5 требует Dart ≥ 3.12, в окружении 3.11.4.
- **Без кодогенерации**: модели написаны вручную, в тестах — рукописный
  dio-фейк (`HttpClientAdapter`), без mocktail/freezed.
- **Деньги**: домен — копейки (`int`, никогда float). Публичный API отдаёт
  рубли строками (`"250.00"`) — строгий парсинг разбиением строки
  (`Money.fromRubles`); форматирование — ru-локаль (`intl`).
- **Секреты**: в репозитории нет; конфиг через `--dart-define`,
  `.env*` в `.gitignore`.

## Запуск

```bash
flutter pub get
flutter gen-l10n
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000/api/v1
```

Параметры сборки (`--dart-define`):

| Параметр             | По умолчанию                    | Назначение                       |
| -------------------- | ------------------------------- | -------------------------------- |
| `API_BASE_URL`       | `http://localhost:4000/api/v1`  | Базовый URL API (конверт `{data}`) |
| `DEFAULT_TENANT_SLUG`| (пусто)                         | Подсказка slug на выборе точки   |
| `PLATFORM_URL`       | (пусто; в debug — фолбэк `http://localhost:3000`) | Базовый URL веб-клиента; экран платформы открывает `/platform/login` |

> **Release-сборка обязана передавать `PLATFORM_URL`** с реальным публичным
> веб-доменом, например:
>
> ```bash
> flutter build web --release \
>   --dart-define=API_BASE_URL=https://api.example.com/api/v1 \
>   --dart-define=PLATFORM_URL=https://food.example.com
> ```
>
> Если в `kReleaseMode` `PLATFORM_URL` не задан или указывает на
> `localhost`/`127.0.0.1`, экран платформы не пытается открыть ссылку и
> показывает локализованное сообщение о неверной конфигурации
> (`PlatformLaunchPolicy`). В debug/тестах незаданный URL фолбэкает на
> `http://localhost:3000`.

Dev-контур: бэкенд из `backend/` (`start.ps1`), сид-точки `demo-shaurma`,
`costroma-grill`; демо-входы — в README бэкенда (секреты приложения не
хранятся: конфиг только через `--dart-define`).

## Quality gates

| Gate                | Результат                                  |
| ------------------- | ------------------------------------------ |
| `flutter analyze`   | 0 issues                                   |
| `flutter test`      | 243 теста — все зелёные                    |
| `flutter build web` | release-сборка успешна (wasm dry run OK)   |
| Runtime (web)       | E2E-сценарий против живого dev-бэкенда     |

Тесты покрывают: `Money` (без float-погрешности), slug/uuid, `ApiError`,
домен корзины (слияние/суммы), transition-машину статусов, парсинг тенанта;
репозитории меню/заказов — через рукописный dio-адаптер (заголовки,
Idempotency-Key, цепочка гостевых токенов, meta-пагинация, 409);
сессия/корзины — MemorySecureStore и SharedPreferences-моки; виджеты —
splash и статус-чип (ru-локализация).

## Не проверено в этом окружении

- Runtime-проверка проведена только на **web** (гостевой сценарий: выбор
  точки → меню → модификаторы → корзина → чекаут → заказ №16 → трекинг
  по гостевому токену → холодный deep-link `/track/…?tenant=…&token=…`
  с явным `X-Tenant-Slug` → отмена гостя: валидация причины, сообщение
  backend «Окно отмены истекло» (409) — против живого dev-бэкенда).
  Оценка завершённого заказа runtime не гонялась (нужен COMPLETED-заказ),
  авторизованные потоки (пароль/OTP, staff-очередь, платформа) — только
  юнит-тесты по контракту.
- Нативные сборки (android/ios/windows/macos/linux) и запуск на устройствах.
- Платформенные реализации secure storage (тесты — in-memory).

Предупреждение сборки web про `cupertino_icons` — безвредно: код не
использует cupertino-иконки, шрифт не бандлится.