# App Store Connect: что куда вставить

Версия 1.0 (сборка 6) отправлена на проверку 25 декабря 2026 с этими текстами и снимками.

## Основное
| Поле | Значение |
|---|---|
| Name (до 30) | Repass: Zal abonementlari |
| Subtitle (до 30) | Абонементы и питание, Ташкент |
| Bundle ID | uz.repass.app |
| SKU | uz.repass.app |
| Primary language | Russian |
| Category | Health & Fitness, вторая — Shopping |
| Price | Free |
| Availability | Uzbekistan (другие страны по желанию) |
| Privacy Policy URL | https://app.repass.uz/privacy |
| Support URL | https://repass.uz |

Имя «Repass» в App Store занято. Под иконкой на iPhone длинное имя обрезается («Repass:Zalabon…»):
в следующей версии лучше поставить там просто «Repass».

## Promotional text (до 170)
Абонементы в фитнес-клубы от владельцев и готовое питание с доставкой по Ташкенту. Предложите свою цену и договоритесь прямо в приложении.

## Description
Repass помогает купить оставшийся срок абонемента в фитнес-клуб у человека, которому он больше не нужен. Срок тот же, а цена обычно ниже.

АБОНЕМЕНТЫ
• Каталог предложений с ценой, сроком и городом
• Сколько выходит в месяц и сколько вы экономите
• Фильтры, сортировка по цене и сроку, избранное
• Пометка у предложений, где возможна рассрочка
• Предложите свою цену и получите уведомление об ответе
• Уведомим, когда появится подходящий абонемент

ПИТАНИЕ
• Готовые рационы от кухонь-партнёров
• Калорийность и цена на разное число дней
• Доставка по Ташкенту

МОЙ АБОНЕМЕНТ
• Сколько дней осталось до конца
• Напоминания за 30, 7 и 1 день
• Данные хранятся только на вашем iPhone

БЕЗОПАСНАЯ СДЕЛКА
Деньги хранит оператор Repass, пока абонемент не переоформят на вас. Не получилось переоформить — вернём всю сумму.

Каталог открыт без входа. Чтобы предложить цену, войдите через Telegram или Apple. Питание заказывают в Telegram-боте Repass. Языки: русский и узбекский.

Repass — независимый сервис. Он не связан с клубами, абонементы которых размещены в приложении.

## Keywords (до 100)
фитнес,спортзал,тренировки,рацион,доставка,еда,клуб,спорт,калории,fitnes,sport,toshkent,ovqat,gym

## App Privacy
Ответ: **Yes, we collect data**. Отметить шесть типов:

| Тип | Зачем он у нас |
|---|---|
| Contact Info → Name | имя для второй стороны сделки |
| Contact Info → Phone Number | телефон для второй стороны сделки |
| Identifiers → User ID | номер аккаунта (Telegram или Apple) |
| Identifiers → Device ID | адрес устройства для уведомлений |
| User Content → Photos or Videos | скриншоты абонемента, который продают |
| User Content → Other User Content | объявления, предложения цены и подписки |
| Usage Data → Product Interaction | какие объявления и контакты открывали |

Для каждого одинаково: цель **App Functionality**, linked to identity — **Yes**, tracking — **No**.
То же самое записано в `Repass/PrivacyInfo.xcprivacy`.

## Age Rating
Получился рейтинг 9+. «Да» на три вопроса, на остальные «нет»:
- пользовательский контент: объявления пишут пользователи, они проходят модерацию;
- реклама: платные объявления ТОП стоят в каталоге выше других;
- темы здоровья или ЗОЖ: рационы с калориями.

## Права на контент
«Да, сторонний контент есть, права есть» (названия и логотипы клубов, фото и видео кухонь, объявления).

## App Review → Notes (вставить как есть)
Repass is a native catalog of fitness memberships resold by their owners and of ready-made meals delivered in Tashkent.

- The catalog works without an account. An account is needed only to make a price offer, see a seller's contacts, start a
  safe deal and get notifications. To review, please use Sign in with Apple: no other account is required. The other
  option signs in to an existing account of our Telegram bot. On the first offer the app asks for a name and a phone,
  which only that seller and our operators see. Please do not send offers to real sellers, or withdraw them right away.
- Account deletion: "Ещё" (More) → the account → "Удалить аккаунт" (Delete account).
- Memberships (gym access) and meal deliveries are real-world goods and services consumed outside the app, so under
  guideline 3.1.3(e) they are not sold with in-app purchase. The app takes no payments. In a safe deal the buyer pays
  our operator directly; "Заказать в Telegram" (Order in Telegram) opens our Telegram bot @repass_uz_bot for meals.
- The app sells no digital content or features.
- A user signed in with Telegram can list their own gym membership for sale ("Мои" → "Продать абонемент"). Placing a
  listing costs 30,000 UZS, stated at the top of the form. The app does not take this payment and has no link to it: the
  invoice is sent by our bot to the user's Telegram chat.
- Listings are written by users and each one is approved by our moderators before it is shown. On a listing, the "…"
  menu has "Пожаловаться" (Report) and "Скрыть объявление" (Hide). Contact: Telegram @s_sarvar.
- Push notifications are sent only about the user's own offers, deals, listings and the alerts they set up.
- The "Мои" (Mine) tab also tracks the user's own membership on the device and schedules local notifications.
- The language (Russian / Uzbek) is changed in the "Ещё" (More) tab.
- Repass is independent. Club names and logos only identify whose membership is being resold.

## Скриншоты
`screenshots/1–5.png` — 1206×2622, обязательный размер «iPhone с Dynamic Island (средний дисплей)».
Для остальных iPhone App Store масштабирует их сам. На снимках не должно быть чужих телефонов и ников.
