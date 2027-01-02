import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ru')];

  /// No description provided for @appTitle.
  ///
  /// In ru, this message translates to:
  /// **'Шаурма'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In ru, this message translates to:
  /// **'Главная'**
  String get navHome;

  /// No description provided for @navMenu.
  ///
  /// In ru, this message translates to:
  /// **'Меню'**
  String get navMenu;

  /// No description provided for @navCart.
  ///
  /// In ru, this message translates to:
  /// **'Корзина'**
  String get navCart;

  /// No description provided for @navProfile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get navProfile;

  /// No description provided for @navMyOrders.
  ///
  /// In ru, this message translates to:
  /// **'Мои заказы'**
  String get navMyOrders;

  /// No description provided for @navStaffOrders.
  ///
  /// In ru, this message translates to:
  /// **'Заказы'**
  String get navStaffOrders;

  /// No description provided for @navTenantSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get navTenantSettings;

  /// No description provided for @navPlatform.
  ///
  /// In ru, this message translates to:
  /// **'Платформа'**
  String get navPlatform;

  /// No description provided for @navCourier.
  ///
  /// In ru, this message translates to:
  /// **'Курьер'**
  String get navCourier;

  /// No description provided for @loadingLabel.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get loadingLabel;

  /// No description provided for @retryButton.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retryButton;

  /// No description provided for @cancelButton.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancelButton;

  /// No description provided for @closeButton.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get closeButton;

  /// No description provided for @confirmButton.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить'**
  String get confirmButton;

  /// No description provided for @errorNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Проблемы с сетью. Проверьте подключение'**
  String get errorNetwork;

  /// No description provided for @errorGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Что-то пошло не так'**
  String get errorGeneric;

  /// No description provided for @offlineBanner.
  ///
  /// In ru, this message translates to:
  /// **'Нет подключения — данные могут быть устаревшими'**
  String get offlineBanner;

  /// No description provided for @loginTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход'**
  String get loginTitle;

  /// No description provided for @identifierLabel.
  ///
  /// In ru, this message translates to:
  /// **'Эл. почта или телефон'**
  String get identifierLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In ru, this message translates to:
  /// **'Пароль'**
  String get passwordLabel;

  /// No description provided for @loginButton.
  ///
  /// In ru, this message translates to:
  /// **'Войти'**
  String get loginButton;

  /// No description provided for @noAccountQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Нет аккаунта?'**
  String get noAccountQuestion;

  /// No description provided for @registerLink.
  ///
  /// In ru, this message translates to:
  /// **'Зарегистрироваться'**
  String get registerLink;

  /// No description provided for @customerRegisterLink.
  ///
  /// In ru, this message translates to:
  /// **'Регистрация в витрине'**
  String get customerRegisterLink;

  /// No description provided for @roleLoginLinksTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для своей роли'**
  String get roleLoginLinksTitle;

  /// No description provided for @roleLoginBackLabel.
  ///
  /// In ru, this message translates to:
  /// **'К общему входу'**
  String get roleLoginBackLabel;

  /// No description provided for @roleLoginTenantOwnerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для владельца точки'**
  String get roleLoginTenantOwnerTitle;

  /// No description provided for @roleLoginTenantOwnerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Управление своей точкой общепита'**
  String get roleLoginTenantOwnerSubtitle;

  /// No description provided for @roleLoginManagerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для менеджера'**
  String get roleLoginManagerTitle;

  /// No description provided for @roleLoginManagerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказы и настройки точки'**
  String get roleLoginManagerSubtitle;

  /// No description provided for @roleLoginStaffTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для сотрудника'**
  String get roleLoginStaffTitle;

  /// No description provided for @roleLoginStaffSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Очередь заказов точки'**
  String get roleLoginStaffSubtitle;

  /// No description provided for @roleLoginCourierTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход курьера'**
  String get roleLoginCourierTitle;

  /// No description provided for @roleLoginCourierSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Доставка и заработок'**
  String get roleLoginCourierSubtitle;

  /// No description provided for @roleLoginCustomerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для покупателя'**
  String get roleLoginCustomerTitle;

  /// No description provided for @roleLoginCustomerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказы в витрине'**
  String get roleLoginCustomerSubtitle;

  /// No description provided for @registerShopTitle.
  ///
  /// In ru, this message translates to:
  /// **'Регистрация точки'**
  String get registerShopTitle;

  /// No description provided for @registerShopHint.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт владельца и новая точка общепита'**
  String get registerShopHint;

  /// No description provided for @nameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Имя'**
  String get nameLabel;

  /// No description provided for @emailLabel.
  ///
  /// In ru, this message translates to:
  /// **'Эл. почта'**
  String get emailLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get phoneLabel;

  /// No description provided for @shopNameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Название точки'**
  String get shopNameLabel;

  /// No description provided for @shopSlugLabel.
  ///
  /// In ru, this message translates to:
  /// **'Слаг точки'**
  String get shopSlugLabel;

  /// No description provided for @shopSlugHint.
  ///
  /// In ru, this message translates to:
  /// **'латиницей, например: my-shawarma'**
  String get shopSlugHint;

  /// No description provided for @createShopButton.
  ///
  /// In ru, this message translates to:
  /// **'Создать точку'**
  String get createShopButton;

  /// No description provided for @haveAccountQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Уже есть аккаунт?'**
  String get haveAccountQuestion;

  /// No description provided for @loginLink.
  ///
  /// In ru, this message translates to:
  /// **'Войти'**
  String get loginLink;

  /// No description provided for @customerRegisterTitle.
  ///
  /// In ru, this message translates to:
  /// **'Регистрация в витрине'**
  String get customerRegisterTitle;

  /// No description provided for @customerRegisterTenant.
  ///
  /// In ru, this message translates to:
  /// **'Витрина: {tenant}'**
  String customerRegisterTenant(Object tenant);

  /// No description provided for @passwordMinHint.
  ///
  /// In ru, this message translates to:
  /// **'Минимум 8 символов'**
  String get passwordMinHint;

  /// No description provided for @tenantPickTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выбор витрины'**
  String get tenantPickTitle;

  /// No description provided for @tenantPickSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Укажите слаг точки общепита, которую хотите открыть'**
  String get tenantPickSubtitle;

  /// No description provided for @tenantSlugLabel.
  ///
  /// In ru, this message translates to:
  /// **'Слаг точки'**
  String get tenantSlugLabel;

  /// No description provided for @tenantSlugHint.
  ///
  /// In ru, this message translates to:
  /// **'например, demo-shaurma'**
  String get tenantSlugHint;

  /// No description provided for @openTenantButton.
  ///
  /// In ru, this message translates to:
  /// **'Открыть витрину'**
  String get openTenantButton;

  /// No description provided for @recentTenantsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Недавние витрины'**
  String get recentTenantsTitle;

  /// No description provided for @tenantLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить точку. Проверьте слаг'**
  String get tenantLoadError;

  /// No description provided for @tenantClosedBadge.
  ///
  /// In ru, this message translates to:
  /// **'Точка не принимает заказы'**
  String get tenantClosedBadge;

  /// No description provided for @changeTenantButton.
  ///
  /// In ru, this message translates to:
  /// **'Сменить точку'**
  String get changeTenantButton;

  /// No description provided for @tenantPickChooseTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выберите точку'**
  String get tenantPickChooseTitle;

  /// No description provided for @tenantPickAccessibleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступные точки'**
  String get tenantPickAccessibleTitle;

  /// No description provided for @tenantPickAccessibleSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Вам доступны следующие точки — выберите одну'**
  String get tenantPickAccessibleSubtitle;

  /// No description provided for @tenantOnboardingTitle.
  ///
  /// In ru, this message translates to:
  /// **'У вас пока нет точки'**
  String get tenantOnboardingTitle;

  /// No description provided for @tenantOnboardingOwnerBody.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт владельца не привязан к точке. Создайте точку при регистрации владельца или обратитесь к администратору платформы.'**
  String get tenantOnboardingOwnerBody;

  /// No description provided for @tenantOnboardingStaffBody.
  ///
  /// In ru, this message translates to:
  /// **'За аккаунтом не закреплена ни одна точка. Обратитесь к администратору вашей точки или введите её слаг вручную.'**
  String get tenantOnboardingStaffBody;

  /// No description provided for @tenantOnboardingRetryButton.
  ///
  /// In ru, this message translates to:
  /// **'Обновить список'**
  String get tenantOnboardingRetryButton;

  /// No description provided for @tenantOnboardingManualButton.
  ///
  /// In ru, this message translates to:
  /// **'Ввести слаг точки'**
  String get tenantOnboardingManualButton;

  /// No description provided for @currentTenantLabel.
  ///
  /// In ru, this message translates to:
  /// **'Текущая точка'**
  String get currentTenantLabel;

  /// No description provided for @allTenantsButton.
  ///
  /// In ru, this message translates to:
  /// **'Все точки'**
  String get allTenantsButton;

  /// No description provided for @tenantSwitcherHint.
  ///
  /// In ru, this message translates to:
  /// **'Переключить точку без выхода из аккаунта'**
  String get tenantSwitcherHint;

  /// No description provided for @guestTenantPickTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выберите точку общепита'**
  String get guestTenantPickTitle;

  /// No description provided for @guestSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Название, адрес или слаг'**
  String get guestSearchHint;

  /// No description provided for @guestPopularTitle.
  ///
  /// In ru, this message translates to:
  /// **'Популярные точки'**
  String get guestPopularTitle;

  /// No description provided for @guestSearchResultsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Результаты поиска'**
  String get guestSearchResultsTitle;

  /// No description provided for @guestSearchEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get guestSearchEmptyTitle;

  /// No description provided for @guestSearchEmptyBody.
  ///
  /// In ru, this message translates to:
  /// **'Не нашли точку? Зарегистрируйте свою.'**
  String get guestSearchEmptyBody;

  /// No description provided for @guestRegisterShopButton.
  ///
  /// In ru, this message translates to:
  /// **'Зарегистрировать точку'**
  String get guestRegisterShopButton;

  /// No description provided for @guestManualSlugTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ввести слаг вручную'**
  String get guestManualSlugTitle;

  /// No description provided for @guestPopularEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Популярные точки появятся позже'**
  String get guestPopularEmpty;

  /// No description provided for @guestHeroTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вкусная шаурма рядом'**
  String get guestHeroTitle;

  /// No description provided for @guestHeroSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Выберите точку — меню, цены и заказ откроются сразу'**
  String get guestHeroSubtitle;

  /// No description provided for @guestPopularBadge.
  ///
  /// In ru, this message translates to:
  /// **'Популярно'**
  String get guestPopularBadge;

  /// No description provided for @guestOrdersCount30d.
  ///
  /// In ru, this message translates to:
  /// **'{count} заказов · 30 д'**
  String guestOrdersCount30d(int count);

  /// No description provided for @guestResultsCount.
  ///
  /// In ru, this message translates to:
  /// **'Найдено точек: {count}'**
  String guestResultsCount(int count);

  /// No description provided for @homeTagline.
  ///
  /// In ru, this message translates to:
  /// **'Горячая шаурма, напитки и комбо — самовывоз или доставка.'**
  String get homeTagline;

  /// No description provided for @homeOpenBadge.
  ///
  /// In ru, this message translates to:
  /// **'Открыто'**
  String get homeOpenBadge;

  /// No description provided for @homeClosedBadge.
  ///
  /// In ru, this message translates to:
  /// **'Закрыто'**
  String get homeClosedBadge;

  /// No description provided for @homeMinOrderLabel.
  ///
  /// In ru, this message translates to:
  /// **'Мин. заказ'**
  String get homeMinOrderLabel;

  /// No description provided for @homeTodayLabel.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня'**
  String get homeTodayLabel;

  /// No description provided for @homeHoursAllDay.
  ///
  /// In ru, this message translates to:
  /// **'Круглосуточно'**
  String get homeHoursAllDay;

  /// No description provided for @homeDayOff.
  ///
  /// In ru, this message translates to:
  /// **'Выходной'**
  String get homeDayOff;

  /// No description provided for @homeCategoriesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Категории'**
  String get homeCategoriesTitle;

  /// No description provided for @homePopularTitle.
  ///
  /// In ru, this message translates to:
  /// **'Популярное'**
  String get homePopularTitle;

  /// No description provided for @homeOpenMenuButton.
  ///
  /// In ru, this message translates to:
  /// **'Открыть меню'**
  String get homeOpenMenuButton;

  /// No description provided for @homeAllMenuLink.
  ///
  /// In ru, this message translates to:
  /// **'Всё меню →'**
  String get homeAllMenuLink;

  /// No description provided for @menuTitle.
  ///
  /// In ru, this message translates to:
  /// **'Меню'**
  String get menuTitle;

  /// No description provided for @searchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск по меню'**
  String get searchHint;

  /// No description provided for @menuEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Меню пусто'**
  String get menuEmpty;

  /// No description provided for @menuLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить меню'**
  String get menuLoadError;

  /// No description provided for @prepTimeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Готовка: {minutes} мин'**
  String prepTimeLabel(Object minutes);

  /// No description provided for @weightLabel.
  ///
  /// In ru, this message translates to:
  /// **'Вес: {grams} г'**
  String weightLabel(Object grams);

  /// No description provided for @caloriesLabel.
  ///
  /// In ru, this message translates to:
  /// **'{kcal} ккал'**
  String caloriesLabel(Object kcal);

  /// No description provided for @unavailableBadge.
  ///
  /// In ru, this message translates to:
  /// **'Нет в наличии'**
  String get unavailableBadge;

  /// No description provided for @modifiersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Дополнения'**
  String get modifiersTitle;

  /// No description provided for @requiredBadge.
  ///
  /// In ru, this message translates to:
  /// **'Обязательно'**
  String get requiredBadge;

  /// No description provided for @modifierError.
  ///
  /// In ru, this message translates to:
  /// **'Выберите обязательные дополнения'**
  String get modifierError;

  /// No description provided for @addToCartButton.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в корзину'**
  String get addToCartButton;

  /// No description provided for @cartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Корзина'**
  String get cartTitle;

  /// No description provided for @cartEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Корзина пуста'**
  String get cartEmpty;

  /// No description provided for @cartEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте позиции из меню'**
  String get cartEmptyHint;

  /// No description provided for @cartItemsCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{Позиций нет} one{# позиция} few{# позиции} many{# позиций} other{# позиций}}'**
  String cartItemsCount(num count);

  /// No description provided for @subtotalLabel.
  ///
  /// In ru, this message translates to:
  /// **'Сумма заказа'**
  String get subtotalLabel;

  /// No description provided for @discountLabel.
  ///
  /// In ru, this message translates to:
  /// **'Скидка'**
  String get discountLabel;

  /// No description provided for @deliveryFeeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Доставка'**
  String get deliveryFeeLabel;

  /// No description provided for @totalLabel.
  ///
  /// In ru, this message translates to:
  /// **'Итого'**
  String get totalLabel;

  /// No description provided for @channelPickup.
  ///
  /// In ru, this message translates to:
  /// **'Самовывоз'**
  String get channelPickup;

  /// No description provided for @channelDelivery.
  ///
  /// In ru, this message translates to:
  /// **'Доставка'**
  String get channelDelivery;

  /// No description provided for @clearCartButton.
  ///
  /// In ru, this message translates to:
  /// **'Очистить корзину'**
  String get clearCartButton;

  /// No description provided for @checkoutButton.
  ///
  /// In ru, this message translates to:
  /// **'Оформить заказ'**
  String get checkoutButton;

  /// No description provided for @noteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий'**
  String get noteLabel;

  /// No description provided for @noteHint.
  ///
  /// In ru, this message translates to:
  /// **'Заметка для кухни или курьера'**
  String get noteHint;

  /// No description provided for @checkoutTitle.
  ///
  /// In ru, this message translates to:
  /// **'Оформление заказа'**
  String get checkoutTitle;

  /// No description provided for @checkoutNameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Ваше имя'**
  String get checkoutNameLabel;

  /// No description provided for @checkoutPhoneLabel.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get checkoutPhoneLabel;

  /// No description provided for @checkoutAddressLabel.
  ///
  /// In ru, this message translates to:
  /// **'Адрес доставки'**
  String get checkoutAddressLabel;

  /// No description provided for @checkoutAddressHint.
  ///
  /// In ru, this message translates to:
  /// **'Улица, дом, квартира, подъезд'**
  String get checkoutAddressHint;

  /// No description provided for @checkoutNoteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий к заказу'**
  String get checkoutNoteLabel;

  /// No description provided for @placeOrderButton.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить заказ'**
  String get placeOrderButton;

  /// No description provided for @requiredFieldsError.
  ///
  /// In ru, this message translates to:
  /// **'Заполните обязательные поля'**
  String get requiredFieldsError;

  /// No description provided for @phoneFormatError.
  ///
  /// In ru, this message translates to:
  /// **'Телефон: 10–15 цифр, например +79001234567'**
  String get phoneFormatError;

  /// No description provided for @orderPlacedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказ оформлен'**
  String get orderPlacedTitle;

  /// No description provided for @orderPlacedMessage.
  ///
  /// In ru, this message translates to:
  /// **'Заказ №{number} принят. Готовность подтвердит точка.'**
  String orderPlacedMessage(Object number);

  /// No description provided for @trackOrderButton.
  ///
  /// In ru, this message translates to:
  /// **'Отслеживать заказ'**
  String get trackOrderButton;

  /// No description provided for @orderScheduledAtLabel.
  ///
  /// In ru, this message translates to:
  /// **'Предзаказ'**
  String get orderScheduledAtLabel;

  /// No description provided for @orderTableLabelLabel.
  ///
  /// In ru, this message translates to:
  /// **'Стол'**
  String get orderTableLabelLabel;

  /// No description provided for @promoCodeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Промокод'**
  String get promoCodeLabel;

  /// No description provided for @promoCodeHint.
  ///
  /// In ru, this message translates to:
  /// **'Введите код'**
  String get promoCodeHint;

  /// No description provided for @promoApplyButton.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get promoApplyButton;

  /// No description provided for @promoRemoveButton.
  ///
  /// In ru, this message translates to:
  /// **'Удалить промокод'**
  String get promoRemoveButton;

  /// No description provided for @promoAppliedLine.
  ///
  /// In ru, this message translates to:
  /// **'Промокод {code}: −{discount}'**
  String promoAppliedLine(String code, String discount);

  /// No description provided for @myOrdersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Мои заказы'**
  String get myOrdersTitle;

  /// No description provided for @myOrdersEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Заказов пока нет'**
  String get myOrdersEmpty;

  /// No description provided for @myOrdersEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Оформленные заказы появятся здесь'**
  String get myOrdersEmptyHint;

  /// No description provided for @orderStatusCreated.
  ///
  /// In ru, this message translates to:
  /// **'Создан'**
  String get orderStatusCreated;

  /// No description provided for @orderStatusConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Подтверждён'**
  String get orderStatusConfirmed;

  /// No description provided for @orderStatusCooking.
  ///
  /// In ru, this message translates to:
  /// **'Готовится'**
  String get orderStatusCooking;

  /// No description provided for @orderStatusReady.
  ///
  /// In ru, this message translates to:
  /// **'Готов'**
  String get orderStatusReady;

  /// No description provided for @orderStatusDelivering.
  ///
  /// In ru, this message translates to:
  /// **'Доставляется'**
  String get orderStatusDelivering;

  /// No description provided for @orderStatusCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Выполнен'**
  String get orderStatusCompleted;

  /// No description provided for @orderStatusCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменён'**
  String get orderStatusCancelled;

  /// No description provided for @orderTrackTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказ №{number}'**
  String orderTrackTitle(Object number);

  /// No description provided for @orderItemsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Состав заказа'**
  String get orderItemsTitle;

  /// No description provided for @orderRefreshButton.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get orderRefreshButton;

  /// No description provided for @orderCancelTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отменить заказ'**
  String get orderCancelTitle;

  /// No description provided for @cancelReasonLabel.
  ///
  /// In ru, this message translates to:
  /// **'Причина отмены'**
  String get cancelReasonLabel;

  /// No description provided for @cancelReasonHint.
  ///
  /// In ru, this message translates to:
  /// **'От 1 до 200 символов'**
  String get cancelReasonHint;

  /// No description provided for @orderCancelUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Отмена недоступна для этого статуса'**
  String get orderCancelUnavailable;

  /// No description provided for @orderCancelledMessage.
  ///
  /// In ru, this message translates to:
  /// **'Заказ отменён'**
  String get orderCancelledMessage;

  /// No description provided for @rateOrderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Оценка заказа'**
  String get rateOrderTitle;

  /// No description provided for @ratingThanks.
  ///
  /// In ru, this message translates to:
  /// **'Спасибо за оценку!'**
  String get ratingThanks;

  /// No description provided for @rateSubmitButton.
  ///
  /// In ru, this message translates to:
  /// **'Отправить оценку'**
  String get rateSubmitButton;

  /// No description provided for @reviewTextLabel.
  ///
  /// In ru, this message translates to:
  /// **'Отзыв (необязательно)'**
  String get reviewTextLabel;

  /// No description provided for @reviewTextHint.
  ///
  /// In ru, this message translates to:
  /// **'Расскажите, как всё прошло'**
  String get reviewTextHint;

  /// No description provided for @scheduleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Когда получить заказ'**
  String get scheduleTitle;

  /// No description provided for @scheduleAsap.
  ///
  /// In ru, this message translates to:
  /// **'Как можно скорее'**
  String get scheduleAsap;

  /// No description provided for @staffOrdersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказы точки'**
  String get staffOrdersTitle;

  /// No description provided for @staffOrdersEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Заказов нет'**
  String get staffOrdersEmpty;

  /// No description provided for @statusFilterAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get statusFilterAll;

  /// No description provided for @nextStatusButton.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get nextStatusButton;

  /// No description provided for @cancelOrderButton.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get cancelOrderButton;

  /// No description provided for @versionConflictMessage.
  ///
  /// In ru, this message translates to:
  /// **'Заказ изменился — обновите список'**
  String get versionConflictMessage;

  /// No description provided for @ordersLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить заказы'**
  String get ordersLoadError;

  /// No description provided for @pageIndicator.
  ///
  /// In ru, this message translates to:
  /// **'Страница {page} из {total}'**
  String pageIndicator(Object page, Object total);

  /// No description provided for @prevPageButton.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get prevPageButton;

  /// No description provided for @nextPageButton.
  ///
  /// In ru, this message translates to:
  /// **'Вперёд'**
  String get nextPageButton;

  /// No description provided for @profileTitle.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get profileTitle;

  /// No description provided for @profileRoleCustomer.
  ///
  /// In ru, this message translates to:
  /// **'Клиент'**
  String get profileRoleCustomer;

  /// No description provided for @profileRoleStaff.
  ///
  /// In ru, this message translates to:
  /// **'Персонал точки'**
  String get profileRoleStaff;

  /// No description provided for @profileRolePlatform.
  ///
  /// In ru, this message translates to:
  /// **'Администратор платформы'**
  String get profileRolePlatform;

  /// No description provided for @profileRoleCourier.
  ///
  /// In ru, this message translates to:
  /// **'Курьер'**
  String get profileRoleCourier;

  /// No description provided for @profileTenantLabel.
  ///
  /// In ru, this message translates to:
  /// **'Точка'**
  String get profileTenantLabel;

  /// No description provided for @logoutButton.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get logoutButton;

  /// No description provided for @themeSectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Тема'**
  String get themeSectionTitle;

  /// No description provided for @themeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Системная'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @guestHint.
  ///
  /// In ru, this message translates to:
  /// **'Войдите, чтобы управлять заказами точки'**
  String get guestHint;

  /// No description provided for @platformUnavailableTitle.
  ///
  /// In ru, this message translates to:
  /// **'Платформа'**
  String get platformUnavailableTitle;

  /// No description provided for @platformUnavailableMessage.
  ///
  /// In ru, this message translates to:
  /// **'Панель платформы доступна только в браузере. Откройте её на сайте, чтобы управлять точками, подписками и аналитикой'**
  String get platformUnavailableMessage;

  /// No description provided for @platformOpenBrowserButton.
  ///
  /// In ru, this message translates to:
  /// **'Открыть в браузере'**
  String get platformOpenBrowserButton;

  /// No description provided for @platformUrlInvalidError.
  ///
  /// In ru, this message translates to:
  /// **'Платформа не настроена: при сборке release задайте PLATFORM_URL с реальным веб-доменом (сейчас URL не задан или указывает на localhost).'**
  String get platformUrlInvalidError;

  /// No description provided for @platformOpenFailedError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть страницу платформы в браузере. Проверьте, что браузер установлен, и попробуйте снова.'**
  String get platformOpenFailedError;

  /// No description provided for @quantityLabel.
  ///
  /// In ru, this message translates to:
  /// **'Количество'**
  String get quantityLabel;

  /// No description provided for @freeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатно'**
  String get freeLabel;

  /// No description provided for @belowMinOrderWarning.
  ///
  /// In ru, this message translates to:
  /// **'Минимальная сумма заказа — {amount}'**
  String belowMinOrderWarning(Object amount);

  /// No description provided for @checkoutChannelTitle.
  ///
  /// In ru, this message translates to:
  /// **'Способ получения'**
  String get checkoutChannelTitle;

  /// No description provided for @customerSectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Контактные данные'**
  String get customerSectionTitle;

  /// No description provided for @passwordLoginTab.
  ///
  /// In ru, this message translates to:
  /// **'Паролем'**
  String get passwordLoginTab;

  /// No description provided for @otpLoginTab.
  ///
  /// In ru, this message translates to:
  /// **'Кодом'**
  String get otpLoginTab;

  /// No description provided for @otpCodeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Код из письма'**
  String get otpCodeLabel;

  /// No description provided for @sendCodeButton.
  ///
  /// In ru, this message translates to:
  /// **'Отправить код'**
  String get sendCodeButton;

  /// No description provided for @otpDevCodeHint.
  ///
  /// In ru, this message translates to:
  /// **'Dev-код: {code}'**
  String otpDevCodeHint(Object code);

  /// No description provided for @changePasswordTitle.
  ///
  /// In ru, this message translates to:
  /// **'Смена пароля'**
  String get changePasswordTitle;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In ru, this message translates to:
  /// **'Текущий пароль'**
  String get currentPasswordLabel;

  /// No description provided for @newPasswordLabel.
  ///
  /// In ru, this message translates to:
  /// **'Новый пароль'**
  String get newPasswordLabel;

  /// No description provided for @changePasswordButton.
  ///
  /// In ru, this message translates to:
  /// **'Сменить пароль'**
  String get changePasswordButton;

  /// No description provided for @passwordChangedMessage.
  ///
  /// In ru, this message translates to:
  /// **'Пароль обновлён'**
  String get passwordChangedMessage;

  /// No description provided for @myOrdersSavedHint.
  ///
  /// In ru, this message translates to:
  /// **'Заказы сохраняются на этом устройстве'**
  String get myOrdersSavedHint;

  /// No description provided for @platformEntryButton.
  ///
  /// In ru, this message translates to:
  /// **'Панель платформы'**
  String get platformEntryButton;

  /// No description provided for @courierEntryButton.
  ///
  /// In ru, this message translates to:
  /// **'Кабинет курьера'**
  String get courierEntryButton;

  /// No description provided for @courierCabinetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Кабинет курьера'**
  String get courierCabinetTitle;

  /// No description provided for @courierStatusWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает курьера'**
  String get courierStatusWaiting;

  /// No description provided for @courierStatusAssigned.
  ///
  /// In ru, this message translates to:
  /// **'Назначено'**
  String get courierStatusAssigned;

  /// No description provided for @courierStatusPickedUp.
  ///
  /// In ru, this message translates to:
  /// **'Забрано'**
  String get courierStatusPickedUp;

  /// No description provided for @courierStatusDelivering.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get courierStatusDelivering;

  /// No description provided for @courierStatusDelivered.
  ///
  /// In ru, this message translates to:
  /// **'Доставлено'**
  String get courierStatusDelivered;

  /// No description provided for @courierStatusCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменено'**
  String get courierStatusCancelled;

  /// No description provided for @courierAcceptButton.
  ///
  /// In ru, this message translates to:
  /// **'Принять'**
  String get courierAcceptButton;

  /// No description provided for @courierPickUpButton.
  ///
  /// In ru, this message translates to:
  /// **'Забрал заказ'**
  String get courierPickUpButton;

  /// No description provided for @courierOnWayButton.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get courierOnWayButton;

  /// No description provided for @courierDeliveredButton.
  ///
  /// In ru, this message translates to:
  /// **'Доставлен'**
  String get courierDeliveredButton;

  /// No description provided for @courierNoAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес не указан'**
  String get courierNoAddress;

  /// No description provided for @courierEmptyFeed.
  ///
  /// In ru, this message translates to:
  /// **'Заданий пока нет'**
  String get courierEmptyFeed;

  /// No description provided for @courierTaskMoneyLine.
  ///
  /// In ru, this message translates to:
  /// **'Сумма заказа: {amount} · Тариф: {tariff}'**
  String courierTaskMoneyLine(Object amount, Object tariff);

  /// No description provided for @courierCustomerLine.
  ///
  /// In ru, this message translates to:
  /// **'Клиент: {name}'**
  String courierCustomerLine(Object name);

  /// No description provided for @courierEarningsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заработок'**
  String get courierEarningsTitle;

  /// No description provided for @courierEarningsLine.
  ///
  /// In ru, this message translates to:
  /// **'Доставок: {count} · Тарифы: {tariff} · Чаевые: {tips}'**
  String courierEarningsLine(Object count, Object tariff, Object tips);

  /// No description provided for @courierEarningsTotalLine.
  ///
  /// In ru, this message translates to:
  /// **'Итого: {total}'**
  String courierEarningsTotalLine(Object total);

  /// No description provided for @courierEarningsPeriodLine.
  ///
  /// In ru, this message translates to:
  /// **'Период: {from} — {to}'**
  String courierEarningsPeriodLine(Object from, Object to);

  /// No description provided for @tenantSettingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки точки'**
  String get tenantSettingsTitle;

  /// No description provided for @logoSectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Логотип'**
  String get logoSectionTitle;

  /// No description provided for @logoUrlLabel.
  ///
  /// In ru, this message translates to:
  /// **'URL логотипа'**
  String get logoUrlLabel;

  /// No description provided for @logoUrlHint.
  ///
  /// In ru, this message translates to:
  /// **'Оставьте поле пустым, чтобы убрать логотип'**
  String get logoUrlHint;

  /// No description provided for @logoUploadButton.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить изображение'**
  String get logoUploadButton;

  /// No description provided for @logoSaveButton.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get logoSaveButton;

  /// No description provided for @logoSavedMessage.
  ///
  /// In ru, this message translates to:
  /// **'Логотип сохранён'**
  String get logoSavedMessage;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
