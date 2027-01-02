// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Шаурма';

  @override
  String get navHome => 'Главная';

  @override
  String get navMenu => 'Меню';

  @override
  String get navCart => 'Корзина';

  @override
  String get navProfile => 'Профиль';

  @override
  String get navMyOrders => 'Мои заказы';

  @override
  String get navStaffOrders => 'Заказы';

  @override
  String get navTenantSettings => 'Настройки';

  @override
  String get navPlatform => 'Платформа';

  @override
  String get navCourier => 'Курьер';

  @override
  String get loadingLabel => 'Загрузка…';

  @override
  String get retryButton => 'Повторить';

  @override
  String get cancelButton => 'Отмена';

  @override
  String get closeButton => 'Закрыть';

  @override
  String get confirmButton => 'Подтвердить';

  @override
  String get errorNetwork => 'Проблемы с сетью. Проверьте подключение';

  @override
  String get errorGeneric => 'Что-то пошло не так';

  @override
  String get offlineBanner => 'Нет подключения — данные могут быть устаревшими';

  @override
  String get loginTitle => 'Вход';

  @override
  String get identifierLabel => 'Эл. почта или телефон';

  @override
  String get passwordLabel => 'Пароль';

  @override
  String get loginButton => 'Войти';

  @override
  String get noAccountQuestion => 'Нет аккаунта?';

  @override
  String get registerLink => 'Зарегистрироваться';

  @override
  String get customerRegisterLink => 'Регистрация в витрине';

  @override
  String get roleLoginLinksTitle => 'Вход для своей роли';

  @override
  String get roleLoginBackLabel => 'К общему входу';

  @override
  String get roleLoginTenantOwnerTitle => 'Вход для владельца точки';

  @override
  String get roleLoginTenantOwnerSubtitle => 'Управление своей точкой общепита';

  @override
  String get roleLoginManagerTitle => 'Вход для менеджера';

  @override
  String get roleLoginManagerSubtitle => 'Заказы и настройки точки';

  @override
  String get roleLoginStaffTitle => 'Вход для сотрудника';

  @override
  String get roleLoginStaffSubtitle => 'Очередь заказов точки';

  @override
  String get roleLoginCourierTitle => 'Вход курьера';

  @override
  String get roleLoginCourierSubtitle => 'Доставка и заработок';

  @override
  String get roleLoginCustomerTitle => 'Вход для покупателя';

  @override
  String get roleLoginCustomerSubtitle => 'Заказы в витрине';

  @override
  String get registerShopTitle => 'Регистрация точки';

  @override
  String get registerShopHint => 'Аккаунт владельца и новая точка общепита';

  @override
  String get nameLabel => 'Имя';

  @override
  String get emailLabel => 'Эл. почта';

  @override
  String get phoneLabel => 'Телефон';

  @override
  String get shopNameLabel => 'Название точки';

  @override
  String get shopSlugLabel => 'Слаг точки';

  @override
  String get shopSlugHint => 'латиницей, например: my-shawarma';

  @override
  String get createShopButton => 'Создать точку';

  @override
  String get haveAccountQuestion => 'Уже есть аккаунт?';

  @override
  String get loginLink => 'Войти';

  @override
  String get customerRegisterTitle => 'Регистрация в витрине';

  @override
  String customerRegisterTenant(Object tenant) {
    return 'Витрина: $tenant';
  }

  @override
  String get passwordMinHint => 'Минимум 8 символов';

  @override
  String get tenantPickTitle => 'Выбор витрины';

  @override
  String get tenantPickSubtitle =>
      'Укажите слаг точки общепита, которую хотите открыть';

  @override
  String get tenantSlugLabel => 'Слаг точки';

  @override
  String get tenantSlugHint => 'например, demo-shaurma';

  @override
  String get openTenantButton => 'Открыть витрину';

  @override
  String get recentTenantsTitle => 'Недавние витрины';

  @override
  String get tenantLoadError => 'Не удалось загрузить точку. Проверьте слаг';

  @override
  String get tenantClosedBadge => 'Точка не принимает заказы';

  @override
  String get changeTenantButton => 'Сменить точку';

  @override
  String get tenantPickChooseTitle => 'Выберите точку';

  @override
  String get tenantPickAccessibleTitle => 'Доступные точки';

  @override
  String get tenantPickAccessibleSubtitle =>
      'Вам доступны следующие точки — выберите одну';

  @override
  String get tenantOnboardingTitle => 'У вас пока нет точки';

  @override
  String get tenantOnboardingOwnerBody =>
      'Аккаунт владельца не привязан к точке. Создайте точку при регистрации владельца или обратитесь к администратору платформы.';

  @override
  String get tenantOnboardingStaffBody =>
      'За аккаунтом не закреплена ни одна точка. Обратитесь к администратору вашей точки или введите её слаг вручную.';

  @override
  String get tenantOnboardingRetryButton => 'Обновить список';

  @override
  String get tenantOnboardingManualButton => 'Ввести слаг точки';

  @override
  String get currentTenantLabel => 'Текущая точка';

  @override
  String get allTenantsButton => 'Все точки';

  @override
  String get tenantSwitcherHint => 'Переключить точку без выхода из аккаунта';

  @override
  String get guestTenantPickTitle => 'Выберите точку общепита';

  @override
  String get guestSearchHint => 'Название, адрес или слаг';

  @override
  String get guestPopularTitle => 'Популярные точки';

  @override
  String get guestSearchResultsTitle => 'Результаты поиска';

  @override
  String get guestSearchEmptyTitle => 'Ничего не найдено';

  @override
  String get guestSearchEmptyBody => 'Не нашли точку? Зарегистрируйте свою.';

  @override
  String get guestRegisterShopButton => 'Зарегистрировать точку';

  @override
  String get guestManualSlugTitle => 'Ввести слаг вручную';

  @override
  String get guestPopularEmpty => 'Популярные точки появятся позже';

  @override
  String get guestHeroTitle => 'Вкусная шаурма рядом';

  @override
  String get guestHeroSubtitle =>
      'Выберите точку — меню, цены и заказ откроются сразу';

  @override
  String get guestPopularBadge => 'Популярно';

  @override
  String guestOrdersCount30d(int count) {
    return '$count заказов · 30 д';
  }

  @override
  String guestResultsCount(int count) {
    return 'Найдено точек: $count';
  }

  @override
  String get homeTagline =>
      'Горячая шаурма, напитки и комбо — самовывоз или доставка.';

  @override
  String get homeOpenBadge => 'Открыто';

  @override
  String get homeClosedBadge => 'Закрыто';

  @override
  String get homeMinOrderLabel => 'Мин. заказ';

  @override
  String get homeTodayLabel => 'Сегодня';

  @override
  String get homeHoursAllDay => 'Круглосуточно';

  @override
  String get homeDayOff => 'Выходной';

  @override
  String get homeCategoriesTitle => 'Категории';

  @override
  String get homePopularTitle => 'Популярное';

  @override
  String get homeOpenMenuButton => 'Открыть меню';

  @override
  String get homeAllMenuLink => 'Всё меню →';

  @override
  String get menuTitle => 'Меню';

  @override
  String get searchHint => 'Поиск по меню';

  @override
  String get menuEmpty => 'Меню пусто';

  @override
  String get menuLoadError => 'Не удалось загрузить меню';

  @override
  String prepTimeLabel(Object minutes) {
    return 'Готовка: $minutes мин';
  }

  @override
  String weightLabel(Object grams) {
    return 'Вес: $grams г';
  }

  @override
  String caloriesLabel(Object kcal) {
    return '$kcal ккал';
  }

  @override
  String get unavailableBadge => 'Нет в наличии';

  @override
  String get modifiersTitle => 'Дополнения';

  @override
  String get requiredBadge => 'Обязательно';

  @override
  String get modifierError => 'Выберите обязательные дополнения';

  @override
  String get addToCartButton => 'Добавить в корзину';

  @override
  String get cartTitle => 'Корзина';

  @override
  String get cartEmpty => 'Корзина пуста';

  @override
  String get cartEmptyHint => 'Добавьте позиции из меню';

  @override
  String cartItemsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '# позиций',
      many: '# позиций',
      few: '# позиции',
      one: '# позиция',
      zero: 'Позиций нет',
    );
    return '$_temp0';
  }

  @override
  String get subtotalLabel => 'Сумма заказа';

  @override
  String get discountLabel => 'Скидка';

  @override
  String get deliveryFeeLabel => 'Доставка';

  @override
  String get totalLabel => 'Итого';

  @override
  String get channelPickup => 'Самовывоз';

  @override
  String get channelDelivery => 'Доставка';

  @override
  String get clearCartButton => 'Очистить корзину';

  @override
  String get checkoutButton => 'Оформить заказ';

  @override
  String get noteLabel => 'Комментарий';

  @override
  String get noteHint => 'Заметка для кухни или курьера';

  @override
  String get checkoutTitle => 'Оформление заказа';

  @override
  String get checkoutNameLabel => 'Ваше имя';

  @override
  String get checkoutPhoneLabel => 'Телефон';

  @override
  String get checkoutAddressLabel => 'Адрес доставки';

  @override
  String get checkoutAddressHint => 'Улица, дом, квартира, подъезд';

  @override
  String get checkoutNoteLabel => 'Комментарий к заказу';

  @override
  String get placeOrderButton => 'Подтвердить заказ';

  @override
  String get requiredFieldsError => 'Заполните обязательные поля';

  @override
  String get phoneFormatError => 'Телефон: 10–15 цифр, например +79001234567';

  @override
  String get orderPlacedTitle => 'Заказ оформлен';

  @override
  String orderPlacedMessage(Object number) {
    return 'Заказ №$number принят. Готовность подтвердит точка.';
  }

  @override
  String get trackOrderButton => 'Отслеживать заказ';

  @override
  String get orderScheduledAtLabel => 'Предзаказ';

  @override
  String get orderTableLabelLabel => 'Стол';

  @override
  String get promoCodeLabel => 'Промокод';

  @override
  String get promoCodeHint => 'Введите код';

  @override
  String get promoApplyButton => 'Применить';

  @override
  String get promoRemoveButton => 'Удалить промокод';

  @override
  String promoAppliedLine(String code, String discount) {
    return 'Промокод $code: −$discount';
  }

  @override
  String get myOrdersTitle => 'Мои заказы';

  @override
  String get myOrdersEmpty => 'Заказов пока нет';

  @override
  String get myOrdersEmptyHint => 'Оформленные заказы появятся здесь';

  @override
  String get orderStatusCreated => 'Создан';

  @override
  String get orderStatusConfirmed => 'Подтверждён';

  @override
  String get orderStatusCooking => 'Готовится';

  @override
  String get orderStatusReady => 'Готов';

  @override
  String get orderStatusDelivering => 'Доставляется';

  @override
  String get orderStatusCompleted => 'Выполнен';

  @override
  String get orderStatusCancelled => 'Отменён';

  @override
  String orderTrackTitle(Object number) {
    return 'Заказ №$number';
  }

  @override
  String get orderItemsTitle => 'Состав заказа';

  @override
  String get orderRefreshButton => 'Обновить';

  @override
  String get orderCancelTitle => 'Отменить заказ';

  @override
  String get cancelReasonLabel => 'Причина отмены';

  @override
  String get cancelReasonHint => 'От 1 до 200 символов';

  @override
  String get orderCancelUnavailable => 'Отмена недоступна для этого статуса';

  @override
  String get orderCancelledMessage => 'Заказ отменён';

  @override
  String get rateOrderTitle => 'Оценка заказа';

  @override
  String get ratingThanks => 'Спасибо за оценку!';

  @override
  String get rateSubmitButton => 'Отправить оценку';

  @override
  String get reviewTextLabel => 'Отзыв (необязательно)';

  @override
  String get reviewTextHint => 'Расскажите, как всё прошло';

  @override
  String get scheduleTitle => 'Когда получить заказ';

  @override
  String get scheduleAsap => 'Как можно скорее';

  @override
  String get staffOrdersTitle => 'Заказы точки';

  @override
  String get staffOrdersEmpty => 'Заказов нет';

  @override
  String get statusFilterAll => 'Все';

  @override
  String get nextStatusButton => 'Далее';

  @override
  String get cancelOrderButton => 'Отменить';

  @override
  String get versionConflictMessage => 'Заказ изменился — обновите список';

  @override
  String get ordersLoadError => 'Не удалось загрузить заказы';

  @override
  String pageIndicator(Object page, Object total) {
    return 'Страница $page из $total';
  }

  @override
  String get prevPageButton => 'Назад';

  @override
  String get nextPageButton => 'Вперёд';

  @override
  String get profileTitle => 'Профиль';

  @override
  String get profileRoleCustomer => 'Клиент';

  @override
  String get profileRoleStaff => 'Персонал точки';

  @override
  String get profileRolePlatform => 'Администратор платформы';

  @override
  String get profileRoleCourier => 'Курьер';

  @override
  String get profileTenantLabel => 'Точка';

  @override
  String get logoutButton => 'Выйти';

  @override
  String get themeSectionTitle => 'Тема';

  @override
  String get themeSystem => 'Системная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get guestHint => 'Войдите, чтобы управлять заказами точки';

  @override
  String get platformUnavailableTitle => 'Платформа';

  @override
  String get platformUnavailableMessage =>
      'Панель платформы доступна только в браузере. Откройте её на сайте, чтобы управлять точками, подписками и аналитикой';

  @override
  String get platformOpenBrowserButton => 'Открыть в браузере';

  @override
  String get platformUrlInvalidError =>
      'Платформа не настроена: при сборке release задайте PLATFORM_URL с реальным веб-доменом (сейчас URL не задан или указывает на localhost).';

  @override
  String get platformOpenFailedError =>
      'Не удалось открыть страницу платформы в браузере. Проверьте, что браузер установлен, и попробуйте снова.';

  @override
  String get quantityLabel => 'Количество';

  @override
  String get freeLabel => 'Бесплатно';

  @override
  String belowMinOrderWarning(Object amount) {
    return 'Минимальная сумма заказа — $amount';
  }

  @override
  String get checkoutChannelTitle => 'Способ получения';

  @override
  String get customerSectionTitle => 'Контактные данные';

  @override
  String get passwordLoginTab => 'Паролем';

  @override
  String get otpLoginTab => 'Кодом';

  @override
  String get otpCodeLabel => 'Код из письма';

  @override
  String get sendCodeButton => 'Отправить код';

  @override
  String otpDevCodeHint(Object code) {
    return 'Dev-код: $code';
  }

  @override
  String get changePasswordTitle => 'Смена пароля';

  @override
  String get currentPasswordLabel => 'Текущий пароль';

  @override
  String get newPasswordLabel => 'Новый пароль';

  @override
  String get changePasswordButton => 'Сменить пароль';

  @override
  String get passwordChangedMessage => 'Пароль обновлён';

  @override
  String get myOrdersSavedHint => 'Заказы сохраняются на этом устройстве';

  @override
  String get platformEntryButton => 'Панель платформы';

  @override
  String get courierEntryButton => 'Кабинет курьера';

  @override
  String get courierCabinetTitle => 'Кабинет курьера';

  @override
  String get courierStatusWaiting => 'Ожидает курьера';

  @override
  String get courierStatusAssigned => 'Назначено';

  @override
  String get courierStatusPickedUp => 'Забрано';

  @override
  String get courierStatusDelivering => 'В пути';

  @override
  String get courierStatusDelivered => 'Доставлено';

  @override
  String get courierStatusCancelled => 'Отменено';

  @override
  String get courierAcceptButton => 'Принять';

  @override
  String get courierPickUpButton => 'Забрал заказ';

  @override
  String get courierOnWayButton => 'В пути';

  @override
  String get courierDeliveredButton => 'Доставлен';

  @override
  String get courierNoAddress => 'Адрес не указан';

  @override
  String get courierEmptyFeed => 'Заданий пока нет';

  @override
  String courierTaskMoneyLine(Object amount, Object tariff) {
    return 'Сумма заказа: $amount · Тариф: $tariff';
  }

  @override
  String courierCustomerLine(Object name) {
    return 'Клиент: $name';
  }

  @override
  String get courierEarningsTitle => 'Заработок';

  @override
  String courierEarningsLine(Object count, Object tariff, Object tips) {
    return 'Доставок: $count · Тарифы: $tariff · Чаевые: $tips';
  }

  @override
  String courierEarningsTotalLine(Object total) {
    return 'Итого: $total';
  }

  @override
  String courierEarningsPeriodLine(Object from, Object to) {
    return 'Период: $from — $to';
  }

  @override
  String get tenantSettingsTitle => 'Настройки точки';

  @override
  String get logoSectionTitle => 'Логотип';

  @override
  String get logoUrlLabel => 'URL логотипа';

  @override
  String get logoUrlHint => 'Оставьте поле пустым, чтобы убрать логотип';

  @override
  String get logoUploadButton => 'Загрузить изображение';

  @override
  String get logoSaveButton => 'Сохранить';

  @override
  String get logoSavedMessage => 'Логотип сохранён';
}
