import PhotosUI
import SwiftUI

/// Selling a membership: the same questions as in the bot. The app takes no money: when placing is paid,
/// the bill comes to the seller's chat with the bot, and the listing goes to the moderators once it is paid.
struct SellView: View {
    static let maxShots = 3
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var club = ""
    @State private var city = ""
    @State private var end: Date?
    @State private var hasFreeze = false
    @State private var freezeText = ""
    @State private var bonusText = ""
    @State private var priceText = ""
    @State private var installment = false
    @State private var text = ""
    @State private var name = ""
    @State private var phone = ""
    @State private var accepted = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var shots: [Shot] = []
    @State private var loading: String?
    @State private var filled: [String] = []
    @State private var fromShot = false
    @State private var dating = false
    @State private var day = Date.now
    @State private var wrong: Problem?
    @State private var reads: [Uploaded.Read] = []
    @State private var advice: Advice?
    @State private var ready = false
    @State private var confirming = false
    @State private var leaving = false
    @State private var sent: Placed?
    @State private var work = Work()

    private enum Spot: Hashable { case club, shots, city, end, freeze, bonus, price, name, phone, accept }
    private struct Problem: Equatable { let at: Spot, text: String }
    private struct Row: Identifiable { let id = UUID(); let key: String, value: String; var strong = false }
    private struct Shot: Identifiable { let id = UUID(); let image: UIImage; let upload: Uploaded }

    private var rules: SellRules? { account.me?.sell }
    private var fit: Bool { club == "1fit" }
    private var percent: Int { rules?.commission ?? 0 }
    private var auto: Bool { fit && rules?.autoPrice == true }
    private var freeze: Int? { Int(freezeText) }
    private var bonus: Int? { Int(bonusText) }
    private var price: Int? { Int(priceText.filter(\.isNumber)) }
    /// What buyers see and what the seller gets.
    private var shown: Int { auto ? advice?.recommended ?? 0 : rules?.shown(price ?? 0) ?? price ?? 0 }
    private var own: Int { auto ? (shown * 100 + (100 + percent) / 2) / (100 + percent) : price ?? 0 }
    /// The last day the buyer gets: 1Fit's bonus days come after the date on the card.
    private var lastDay: Date? { end.flatMap { Day.calendar.date(byAdding: .day, value: fit ? min(bonus ?? 0, 365) : 0, to: $0) } }
    /// One payment for every month left, from two months on: as the server counts it.
    private var plan: (months: Int, monthly: Int)? {
        guard let lastDay else { return nil }
        let days = Day.left(to: lastDay), months = days >= 60 ? Int((Double(days) / 30.4375).rounded()) : 0
        return months >= 2 ? (months, (own + months - 1) / months) : nil
    }
    private var leftText: String {
        let days = max(0, lastDay.map(Day.left) ?? 0)
        return days >= 60 ? L("\(Int((Double(days) / 30.4375).rounded())) мес.", "\(Int((Double(days) / 30.4375).rounded())) ой") : L("\(days) дн.", "\(days) кун")
    }
    private var touched: Bool { !club.isEmpty || !shots.isEmpty || end != nil || price != nil || !text.isEmpty }
    private var live: OwnListing? {
        guard let max = rules?.max, max > 0 else { return nil }
        let live = account.mine.filter { $0.live == true }
        return live.count >= max ? live.first : nil
    }
    /// The first thing still missing: said under its field when the seller presses «Send».
    private var missing: Problem? {
        if club.isEmpty { return Problem(at: .club, text: L("Выберите клуб.", "Клубни танланг.")) }
        if rules?.shotRequired == true && shots.isEmpty { return Problem(at: .shots, text: L("Прикрепите скриншот абонемента.", "Абонемент скриншотини бириктиринг.")) }
        if city.isEmpty { return Problem(at: .city, text: L("Выберите город.", "Шаҳарни танланг.")) }
        if end == nil { return Problem(at: .end, text: L("Укажите, до какого числа действует абонемент.", "Абонемент қайси кунгача амал қилишини кўрсатинг.")) }
        if hasFreeze && !(1...365).contains(freeze ?? 0) { return Problem(at: .freeze, text: L("Укажите дни заморозки: от 1 до 365.", "Музлатиш кунларини кўрсатинг: 1 дан 365 гача.")) }
        if fit && !(0...365).contains(bonus ?? 0) { return Problem(at: .bonus, text: L("Бонусных дней может быть от 0 до 365.", "Бонус кунлар 0 дан 365 гача бўлади.")) }
        if own <= 0 { return Problem(at: .price, text: L("Укажите цену.", "Нархни кўрсатинг.")) }
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return Problem(at: .name, text: L("Укажите имя.", "Исмингизни ёзинг.")) }
        if phone.filter(\.isNumber).count < 9 { return Problem(at: .phone, text: L("Укажите телефон.", "Телефон рақамингизни ёзинг.")) }
        if !accepted { return Problem(at: .accept, text: percent > 0 ? L("Отметьте согласие с офертой и комиссией.", "Оферта ва комиссияга розилигингизни белгиланг.") : L("Отметьте согласие с офертой.", "Офертага розилигингизни белгиланг.")) }
        return nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let sent { done(sent) }
                else if account.me?.apple == true {
                    ContentUnavailableView(L("Нужен вход через Telegram", "Telegram орқали кириш керак"), systemImage: "paperplane", description: Text(L("Вы вошли через Apple. Чтобы продать абонемент, выйдите в «Ещё» → «Аккаунт» и войдите через Telegram: туда приходят счёт за размещение и сообщения о проверке.", "Сиз Apple орқали киргансиз. Абонемент сотиш учун «Яна» → «Аккаунт» бўлимида чиқиб, Telegram орқали киринг: жойлаш ҳисоби ва текширув хабарлари ўша ерга келади.")))
                }
                else if ready && account.me != nil && rules == nil { // a server from before the form
                    ContentUnavailableView(L("Форма пока недоступна", "Форма ҳозирча ишламаяпти"), systemImage: "wrench", description: Text(L("Мы обновляем сервис. Попробуйте позже.", "Хизматни янгилаяпмиз. Кейинроқ уриниб кўринг.")))
                }
                else if ready && rules == nil { Offline { await account.refresh() } }
                else if !ready { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
                else if let live {
                    ContentUnavailableView(L("У вас уже есть объявление", "Сизда эълон бор"), systemImage: "ticket", description: Text(L("№\(live.id): \(MyListingsView.status(live.status).lowercased()). Одновременно можно разместить одно. Снимите его или отметьте проданным в «Моих объявлениях».", "№\(live.id): \(MyListingsView.status(live.status).lowercased()). Бир вақтда битта эълон жойлаш мумкин. Уни «Эълонларим» бўлимида олиб ташланг ёки сотилган деб белгиланг.")))
                }
                else { form }
            }
            .background(Color.page)
            .navigationTitle(L("Продать абонемент", "Абонемент сотиш")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sent == nil ? L("Отмена", "Бекор қилиш") : L("Закрыть", "Ёпиш")) { if touched && sent == nil { leaving = true } else { dismiss() } }
                }
            }
            .confirmationDialog(L("Закрыть форму? Введённое не сохранится.", "Форма ёпилсинми? Киритилганлар сақланмайди."), isPresented: $leaving, titleVisibility: .visible) {
                Button(L("Закрыть без сохранения", "Сақламасдан ёпиш"), role: .destructive) { dismiss() }
            }
        }
        .interactiveDismissDisabled(touched && sent == nil)
        .working(work)
        .task {
            guard !ready else { return }
            if account.me == nil { await account.refresh() }
            name = account.me?.name ?? ""; phone = account.me?.phone ?? ""
            try? await account.loadMine() // the server checks the limit again
            ready = true
        }
    }

    private var form: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 12) {
                    if let fee = rules?.fee, fee > 0 {
                        Label(L("Размещение объявления платное: \(sum(fee)), один раз. Счёт придёт в чат с ботом Repass в Telegram после отправки. Изменять объявление потом бесплатно.", "Эълон жойлаш пулли: \(sum(fee)), бир марта. Юборгандан кейин ҳисоб Telegram’даги Repass боти чатига келади. Кейин эълонни ўзгартириш бепул."), systemImage: "creditcard")
                            .font(.app(.subheadline)).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
                    }
                    hint(L("Покупатели увидят ваше имя, телефон и Telegram и свяжутся с вами напрямую. Мы не спрашиваем пароли и коды входа.", "Харидорлар исмингиз, телефонингиз ва Telegram’ингизни кўриб, сиз билан тўғридан-тўғри боғланади. Биз пароль ва кириш кодларини сўрамаймиз.")).padding(.horizontal, 4)
                    clubCard
                    shotCard
                    placeCard
                    freezeCard
                    if fit && (auto || advice != nil) { adviceCard }
                    if !auto || plan != nil { priceCard }
                    if percent > 0 && own > 0 { feeCard }
                    group {
                        field(L("Описание", "Тавсиф"), side: rules.map { "\(text.count)/\($0.descMax)" }) {
                            TextField(L("Условия, остаток посещений и т. п. Без телефонов, @username и ссылок.", "Шартлар, қолган ташрифлар ва ҳ.к. Телефон, @username ва ҳаволаларсиз."), text: $text, axis: .vertical).lineLimit(3...8)
                                .onChange(of: text) { if let max = rules?.descMax, text.count > max { text = String(text.prefix(max)) } }
                        }
                    }
                    SectionTitle(L("Контакты для покупателей", "Харидорлар учун контактлар"))
                    group {
                        field(L("Ваше имя", "Исмингиз"), at: .name) { TextField(L("Имя", "Исм"), text: $name).textContentType(.name) }
                        Divider()
                        field(L("Телефон", "Телефон"), at: .phone, hint: contactsHint) { TextField("+998 90 123 45 67", text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber) }
                    }
                    if let link = rules?.instagram.flatMap(URL.init(string:)) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("Подпишитесь, пожалуйста, на наш Instagram: там новости Repass и свежие абонементы.", "Instagram’имизга обуна бўлинг: у ерда Repass янгиликлари ва янги абонементлар."))
                            Link(destination: link) { Text(L("Подписаться на Instagram", "Instagram’га обуна бўлиш")).font(.app(.headline)).frame(maxWidth: .infinity).padding(.vertical, 14).overlay { Capsule().stroke(Color.line, lineWidth: 1.5) } }
                        }.card()
                    }
                    acceptCard
                    Button(L("Отправить на модерацию", "Текширувга юбориш")) {
                        hideKeyboard()
                        wrong = missing
                        if let wrong { withAnimation { reader.scrollTo(wrong.at, anchor: .center) } } else { confirming = true }
                    }.buttonStyle(MainButton()).disabled(loading != nil).opacity(loading == nil ? 1 : 0.4)
                }.padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(L("Готово", "Тайёр")) { hideKeyboard() } } }
        .task(id: "\(club) \(end.map(Day.code) ?? "") \(bonusText)") {
            guard fit, let end else { advice = nil; return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let fresh = try? await account.advice(end: end, bonus: bonus ?? 0)
            if !Task.isCancelled { advice = fresh ?? nil }
        }
        .onChange(of: picked) { if !picked.isEmpty { let items = picked; picked = []; upload(items) } }
        .sheet(isPresented: $dating) { dateSheet }
        .sheet(isPresented: $confirming) { confirmSheet }
    }

    // MARK: the cards, in the bot's order

    private var clubCard: some View {
        group {
            field(L("Клуб", "Клуб"), at: .club, hint: L("Рекомендуемую цену считаем только для 1Fit, для других клубов цену указываете вы.", "Тавсия этилган нархни фақат 1Fit учун ҳисоблаймиз, бошқа клублар учун нархни ўзингиз кўрсатасиз.")) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                    ForEach(Names.clubOrder, id: \.self) { code in
                        Button { pick(code) } label: {
                            ClubTag(club: code, lines: 2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                                .background(Color.page, in: .rect(cornerRadius: 14))
                                .overlay { RoundedRectangle(cornerRadius: 14).stroke(club == code ? Color.accent : .clear, lineWidth: 2) }.contentShape(.rect)
                        }.buttonStyle(.plain).accessibilityAddTraits(club == code ? .isSelected : [])
                    }
                }.padding(.vertical, 4)
            }
        }
    }
    private var shotCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L("Скриншоты абонемента (\(shots.count)/\(Self.maxShots))", "Абонемент скриншотлари (\(shots.count)/\(Self.maxShots))"), systemImage: "lock")
            hint((rules?.shotRequired == true ? L("Обязательно, до 3. ", "Мажбурий, 3 тагача. ") : L("Необязательно, до 3. ", "Мажбурий эмас, 3 тагача. "))
                + L("Карточка абонемента из приложения клуба с датой окончания и днями заморозки. Для 1Fit заполним их сами. Видит только администратор, покупатели их не увидят.", "Клуб иловасидаги тугаш санаси ва музлатиш кунлари кўринган карточка. 1Fit учун уларни ўзимиз тўлдирамиз. Фақат администратор кўради, харидорлар кўрмайди."))
            if !shots.isEmpty {
                HStack(spacing: 12) {
                    ForEach(shots) { shot in
                        Image(uiImage: shot.image).resizable().scaledToFill().frame(width: 84, height: 120).clipShape(.rect(cornerRadius: 12))
                            .overlay(alignment: .topTrailing) {
                                Button { shots.removeAll { $0.id == shot.id } } label: {
                                    Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white, Color.ink).padding(4)
                                }.buttonStyle(.plain).accessibilityLabel(L("Убрать скриншот", "Скриншотни олиб ташлаш"))
                            }
                    }
                }
            }
            if let loading { HStack(spacing: 10) { ProgressView(); Text(loading).font(.app(.subheadline)) } }
            else if shots.count < Self.maxShots {
                PhotosPicker(selection: $picked, maxSelectionCount: Self.maxShots - shots.count, matching: .images) { pill(L("Прикрепить", "Бириктириш")) }.buttonStyle(.plain)
            }
            if !filled.isEmpty { Label(L("Заполнили по скриншоту: \(filled.joined(separator: ", ")). Проверьте.", "Скриншот бўйича тўлдирдик: \(filled.joined(separator: ", ")). Текширинг."), systemImage: "checkmark.circle").font(.app(.footnote)) }
            error(.shots)
        }.card().id(Spot.shots)
    }
    private var placeCard: some View {
        group {
            field(L("Город", "Шаҳар"), at: .city) {
                Menu {
                    Picker(L("Город", "Шаҳар"), selection: $city) {
                        ForEach((rules?.cities ?? []).sorted { Names.city($0) < Names.city($1) }, id: \.self) { Text(Names.city($0)).tag($0) }
                    }
                } label: { choice(city.isEmpty ? L("Выберите город", "Шаҳарни танланг") : Names.city(city), empty: city.isEmpty, icon: "chevron.up.chevron.down") }
                    .accessibilityLabel(L("Город", "Шаҳар")).accessibilityValue(city.isEmpty ? "" : Names.city(city))
            }
            Divider()
            field(L("Действует до", "Амал қилиш муддати"), at: .end) {
                Button { hideKeyboard(); day = end ?? Day.calendar.date(byAdding: .month, value: 6, to: .now)!; dating = true } label: {
                    if let end, fromShot {
                        HStack { Text(L("Со скриншота: до \(Day.text(end))", "Скриншотдан: \(Day.text(end)) гача")); Spacer(); pill(L("Исправить", "Тузатиш")) }.contentShape(.rect)
                    } else { choice(end.map(Day.text) ?? L("Выберите дату", "Санани танланг"), empty: end == nil, icon: "calendar") }
                }.buttonStyle(.plain)
            }
        }
    }
    private var freezeCard: some View {
        group {
            check($hasFreeze) { Label(L("Остались дни заморозки", "Музлатиш кунлари қолган"), systemImage: "snowflake") }
            if hasFreeze {
                Divider()
                field(L("Сколько дней заморозки осталось", "Неча кун музлатиш қолди"), at: .freeze) { digits("20", $freezeText, 3) }
            }
            if fit {
                Divider()
                field(L("Бонусные дни 1Fit", "1Fit бонус кунлари"), at: .bonus, hint: L("Плашка «Бонусные дни» на карточке 1Fit. Они начнутся после основного срока, покупатель получит их сверху. Нет: оставьте пустым.", "1Fit картасидаги «Бонусли кунлар». Улар асосий муддатдан кейин бошланади, харидор уларни устига олади. Йўқ бўлса, бўш қолдиринг.")) { digits("60", $bonusText, 3) }
            }
        }
    }
    @ViewBuilder private var adviceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(auto ? L("Цена продажи", "Сотув нархи") : L("Рекомендуемая цена", "Тавсия этилган нарх"), systemImage: "lightbulb").font(.app(.subheadline)).foregroundStyle(Color.hint)
            if let advice {
                let good = auto ? advice.recommended : rules?.own(of: advice.recommended) ?? advice.recommended
                let seen = auto ? good : rules?.shown(good) ?? good
                HStack {
                    Text(sum(good)).font(.app(.title2).bold())
                    Spacer()
                    if !auto { Button { priceText = money(good); wrong = nil } label: { pill(L("Поставить", "Қўйиш")) }.buttonStyle(.plain) }
                }
                if auto { hint(L("Рассчитана автоматически по ценам 1Fit и по тому, сколько дней осталось. Пока абонемент не продан, цена каждый день немного снижается.", "1Fit нархлари ва қолган кунлар бўйича автоматик ҳисобланди. Абонемент сотилмагунча нарх ҳар куни бироз пасаяди.")) }
                else if percent > 0 { hint(L("Это сумма, которую получите вы, её и впишите. Комиссия Repass \(percent)% добавится сверху: покупатели увидят \(sum(seen)).", "Бу сиз оладиган сумма, шуни ёзинг. Repass комиссияси \(percent)% устига қўшилади: харидорлар \(sum(seen)) кўради.")) }
                if let fit = advice.fitTotal { hint(L("Покупатель заплатит за \(leftText) всего \(sum(seen)), а в 1Fit те же дни стоят \(sum(fit)): на \(advice.saving)% дешевле.", "Харидор \(leftText) учун жами \(sum(seen)) тўлайди, 1Fit’да эса шу кунлар \(sum(fit)): \(advice.saving)% арзонроқ.")) }
                if !auto { hint(L("Нажмите «Поставить» или впишите свою цену ниже.", "«Қўйиш»ни босинг ёки пастда ўз нархингизни ёзинг.")) }
            } else { hint(L("Укажите дату окончания, и цена рассчитается сама.", "Тугаш санасини киритинг, нарх ўзи ҳисобланади.")) }
            if auto { error(.price) }
        }.card().id(auto ? Spot.price : nil)
    }
    private var priceCard: some View {
        group {
            if !auto {
                field(L("Цена", "Нарх"), at: .price, hint: percent > 0 ? L("Сколько вы хотите получить, в сумах. Комиссия Repass \(percent)% добавится сверху", "Қанча олмоқчисиз, сўмда. Repass комиссияси \(percent)% устига қўшилади") : L("Полная цена для покупателя, в сумах", "Харидор учун тўлиқ нарх, сўмда")) {
                    TextField("2 000 000", text: $priceText).keyboardType(.numberPad).accessibilityLabel(L("Цена", "Нарх"))
                        .onChange(of: priceText) {
                            let n = Int(priceText.filter(\.isNumber).prefix(9)) ?? 0, clean = n > 0 ? money(n) : ""
                            if clean != priceText { priceText = clean }
                        }
                }
            }
            if let plan {
                if !auto { Divider() }
                field(L("Как покупатель может платить", "Харидор қандай тўлаши мумкин"), hint: payHint(plan.months, plan.monthly)) {
                    HStack(spacing: 4) { way(false, L("Только полная оплата", "Фақат тўлиқ тўлов")); way(true, L("Можно в рассрочку", "Бўлиб тўлаш мумкин")) }
                        .fixedSize(horizontal: false, vertical: true).padding(4).background(Color.page, in: .rect(cornerRadius: 24)).padding(.vertical, 4)
                }
            }
        }
    }
    private func way(_ on: Bool, _ title: String) -> some View {
        Button { installment = on } label: {
            Text(title).font(.app(.subheadline).weight(installment == on ? .semibold : .regular)).multilineTextAlignment(.center)
                .padding(.horizontal, 8).padding(.vertical, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(installment == on ? Color.accent : .clear, in: .rect(cornerRadius: 20)).foregroundStyle(installment == on ? Color.onAccent : .primary).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(installment == on ? .isSelected : [])
    }
    private func payHint(_ months: Int, _ monthly: Int) -> String {
        guard installment else { return L("Покупатель платит всю сумму одним платежом.", "Харидор бутун суммани битта тўлов билан тўлайди.") }
        guard own > 0 else { return L("Укажите цену, и платёж в месяц посчитается сам.", "Нархни киритинг, ойлик тўлов ўзи ҳисобланади.") }
        let fee = rules?.installmentFee ?? 0
        return L("\(sum(monthly)) в месяц · \(months) мес", "Ойига \(sum(monthly)) · \(months) ой")
            + (percent > 0 ? L(". Это платежи вам. Комиссию Repass, \(sum(fee)) вместо \(percent)%, покупатель платит сразу и отдельно. Всего он заплатит \(sum(own + fee)), вы получите \(sum(own)).", ". Бу сизга тўловлар. Repass комиссиясини, \(percent)% ўрнига \(sum(fee)), харидор дарҳол ва алоҳида тўлайди. У жами \(sum(own + fee)) тўлайди, сиз \(sum(own)) оласиз.") : "")
    }
    private var feeCard: some View {
        group {
            line(Row(key: L("Покупатели увидят", "Харидорлар кўради"), value: sum(shown), strong: true))
            Divider()
            line(Row(key: L("Комиссия Repass \(percent)%", "Repass комиссияси \(percent)%"), value: sum(shown - own)))
            Divider()
            line(Row(key: L("Вы получите", "Сиз оласиз"), value: sum(own), strong: true))
            hint(L("Комиссию Repass берёт только при «Безопасной сделке»: её платит покупатель, она уже в цене.", "Repass комиссияни фақат «Хавфсиз битим»да олади: уни харидор тўлайди, у нархга киритилган.")).padding(.horizontal, 16).padding(.bottom, 14)
        }
    }
    private var acceptCard: some View {
        group {
            check($accepted) {
                Text(.init(L("Я принимаю [публичную оферту](\(Links.offer)) и [пользовательское соглашение](\(Links.terms)).", "[Оммавий оферта](\(Links.offer)) ва [фойдаланувчи келишуви](\(Links.terms))ни қабул қиламан.")
                    + (percent > 0 ? L(" Комиссия Repass \(percent)% добавляется к моей цене сверху: при «Безопасной сделке через Repass» её платит покупатель.", " Repass комиссияси \(percent)% нархим устига қўшилади: «Repass орқали хавфсиз битим»да уни харидор тўлайди.") : ""))).tint(.blue)
            }
            if wrong?.at == .accept { error(.accept).padding(.horizontal, 16).padding(.bottom, 12) }
        }.id(Spot.accept)
    }

    // MARK: the pieces

    private func group<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }.frame(maxWidth: .infinity, alignment: .leading).background(Color.surface, in: .rect(cornerRadius: 18))
    }
    private func field<C: View>(_ title: String, at spot: Spot? = nil, side: String? = nil, hint note: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text(title); Spacer(); if let side { Text(side).monospacedDigit() } }.font(.app(.caption)).foregroundStyle(spot != nil && wrong?.at == spot ? Color.danger : Color.hint)
            content()
            if let note { hint(note, .caption) }
            if let spot { error(spot) }
        }.padding(.horizontal, 16).padding(.vertical, 12).id(spot)
    }
    @ViewBuilder private func error(_ spot: Spot) -> some View {
        if let wrong, wrong.at == spot { Text(wrong.text).font(.app(.footnote)).foregroundStyle(Color.danger) }
    }
    private func hint(_ s: String, _ size: Font.TextStyle = .footnote) -> some View {
        Text(s).font(.app(size)).foregroundStyle(Color.hint).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }
    private func pill(_ s: String) -> some View {
        Text(s).font(.app(.subheadline).weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 9).background(Color.tint, in: .capsule).contentShape(.capsule)
    }
    private func choice(_ s: String, empty: Bool, icon: String) -> some View {
        HStack { Text(s).foregroundStyle(empty ? Color.hint : .primary); Spacer(); Image(systemName: icon).foregroundStyle(Color.hint) }.frame(minHeight: 28).contentShape(.rect)
    }
    private func check<C: View>(_ on: Binding<Bool>, @ViewBuilder _ label: () -> C) -> some View {
        HStack(spacing: 12) {
            Image(systemName: on.wrappedValue ? "checkmark.square.fill" : "square").font(.system(size: 24)).foregroundStyle(on.wrappedValue ? Color.accent : Color.hint).accessibilityHidden(true)
            label().frame(maxWidth: .infinity, alignment: .leading)
        }.padding(16).contentShape(.rect).onTapGesture { on.wrappedValue.toggle(); wrong = nil }
            .accessibilityElement(children: .combine).accessibilityAddTraits(on.wrappedValue ? [.isButton, .isSelected] : .isButton).accessibilityAction { on.wrappedValue.toggle() }
    }
    private func digits(_ sample: String, _ value: Binding<String>, _ max: Int) -> some View {
        TextField(sample, text: value).keyboardType(.numberPad)
            .onChange(of: value.wrappedValue) { let clean = String(value.wrappedValue.filter(\.isNumber).prefix(max)); if clean != value.wrappedValue { value.wrappedValue = clean } }
    }
    private func line(_ row: Row) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(row.key).foregroundStyle(Color.hint)
            Spacer(minLength: 0)
            Text(row.value).fontWeight(row.strong ? .bold : .regular).multilineTextAlignment(.trailing)
        }.padding(.horizontal, 16).padding(.vertical, 14).accessibilityElement(children: .combine)
    }
    private func hideKeyboard() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
    private func pick(_ code: String) {
        club = code; wrong = nil
        if fit { let kept = reads; reads = []; kept.forEach { apply($0) } } else { bonusText = "" }
    }
    private var contactsHint: String {
        let tg = account.me?.username ?? ""
        return tg.isEmpty ? L("Их увидят все в объявлении. У вас нет @username, поэтому покупатели смогут только позвонить.", "Уларни эълонда ҳамма кўради. Сизда @username йўқ, харидорлар фақат қўнғироқ қила олади.")
            : L("Их увидят все в объявлении. Telegram берём из вашего профиля: @\(tg).", "Уларни эълонда ҳамма кўради. Telegram профилингиздан олинади: @\(tg).")
    }

    private var dateSheet: some View {
        VStack(spacing: 8) {
            Text(L("Действует до", "Амал қилиш муддати")).font(.app(.headline)).padding(.top, 20)
            DatePicker("", selection: $day, in: Date.now..., displayedComponents: .date).datePickerStyle(.wheel).labelsHidden()
                .environment(\.timeZone, Day.calendar.timeZone).environment(\.calendar, Day.calendar)
            Button(L("Готово", "Тайёр")) { end = day; fromShot = false; wrong = nil; dating = false }.buttonStyle(MainButton())
        }.padding(.horizontal, 16).padding(.bottom, 12).presentationDetents([.height(360)]).presentationBackground(Color.page)
    }

    /// What the seller confirms: what is given away, for how much, and how buyers reach them.
    private var summary: [Row] {
        var rows = [Row(key: L("Клуб", "Клуб"), value: Names.club(club)), Row(key: L("Город", "Шаҳар"), value: Names.city(city))]
        if let lastDay { rows.append(Row(key: L("Отдаёте", "Берасиз"), value: L("\(leftText), до \(Day.text(lastDay))", "\(leftText), \(Day.text(lastDay)) гача"), strong: true)) }
        rows.append(Row(key: L("Заморозка", "Музлатиш"), value: hasFreeze ? L("осталось \(freeze ?? 0) дн.", "\(freeze ?? 0) кун қолди") : L("нет", "йўқ")))
        if fit, let bonus, bonus > 0 { rows.append(Row(key: L("Бонусные дни", "Бонус кунлари"), value: L("+\(bonus) дн.", "+\(bonus) кун"))) }
        rows.append(Row(key: percent > 0 ? L("Покупатели увидят", "Харидорлар кўради") : L("Цена", "Нарх"), value: sum(shown), strong: true))
        if percent > 0 {
            rows.append(Row(key: L("Комиссия Repass \(percent)%", "Repass комиссияси \(percent)%"), value: sum(shown - own)))
            rows.append(Row(key: L("Вы получите", "Сиз оласиз"), value: sum(own), strong: true))
        }
        rows.append(Row(key: L("Оплата", "Тўлов"), value: installment && plan != nil ? L("\(sum(plan!.monthly)) в месяц · \(plan!.months) мес.", "Ойига \(sum(plan!.monthly)) · \(plan!.months) ой") : L("Только полная оплата", "Фақат тўлиқ тўлов")))
        rows.append(Row(key: L("Видят покупатели", "Харидорлар кўради"), value: ([name, phone] + (account.me.map { $0.username.isEmpty ? [] : ["@\($0.username)"] } ?? [])).joined(separator: ", ")))
        rows.append(Row(key: L("Скриншотов", "Скриншотлар"), value: String(shots.count)))
        if let fee = rules?.fee, fee > 0 { rows.append(Row(key: L("Размещение", "Эълон жойлаш"), value: sum(fee), strong: true)) }
        return rows
    }
    private var confirmSheet: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text(L("Проверьте объявление", "Эълонни текширинг")).font(.app(.title3).bold()).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
                group { ForEach(summary) { row in line(row); Divider() } }
                Button(L("Всё верно, отправить", "Ҳаммаси тўғри, юбориш")) { confirming = false; submit() }.buttonStyle(MainButton())
                Button(L("Исправить", "Тузатиш")) { confirming = false }.font(.app(.headline)).padding(.vertical, 10)
            }.padding(16)
        }.presentationBackground(Color.page).presentationDragIndicator(.visible)
    }

    private func upload(_ items: [PhotosPickerItem]) {
        filled = []; wrong = nil
        Task {
            for (i, item) in items.enumerated() {
                loading = L("Загружаем скриншот \(i + 1) из \(items.count)…", "Скриншот юкланмоқда: \(i + 1)/\(items.count)…")
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let jpeg = image.forUpload() else {
                        throw Failure(status: 0, code: "photo", message: L("Не удалось открыть изображение. Выберите другое.", "Расмни очиб бўлмади. Бошқасини танланг."))
                    }
                    let up = try await account.upload(screenshot: jpeg)
                    shots.append(Shot(image: image, upload: up))
                    apply(up.read)
                } catch { if !(error is CancellationError) { work.problem = error.localizedDescription } }
            }
            loading = nil
        }
    }
    /// What the server read off the card. Its date wins over an empty or earlier-read one, never over one set by hand.
    private func apply(_ read: Uploaded.Read?) {
        guard let read else { return }
        guard fit else { reads.append(read); return } // it reads 1Fit's card only: kept until that club is picked
        if end == nil || fromShot, let day = Day.parse(read.endDate) { end = day; fromShot = true; filled.append(L("Действует до", "Амал қилиш муддати")) }
        if !hasFreeze, let n = read.freezeDays, n > 0 { hasFreeze = true; freezeText = String(n); filled.append(L("Заморозка", "Музлатиш")) }
        if bonusText.isEmpty, let n = read.bonusDays, n > 0 { bonusText = String(n); filled.append(L("Бонусные дни", "Бонус кунлари")) }
    }

    private func submit() {
        guard missing == nil, let end else { return }
        work.run {
            sent = try await account.place([
                "kind": "membership", "club": club, "city": city, "end_date": Day.code(end), "freeze_days": hasFreeze ? freeze ?? 0 : 0,
                "bonus_days": fit ? bonus ?? 0 : 0, "price": own, "installment": installment && plan != nil, "description": text, "name": name, "phone": phone,
                "screenshots": shots.map { ["file_id": $0.upload.fileId, "sig": $0.upload.sig] }, "accept": accepted,
            ])
        }
    }

    private func done(_ p: Placed) -> some View {
        ContentUnavailableView {
            Label(p.unpaid == true ? L("Объявление №\(p.id) сохранено", "№\(p.id) эълон сақланди") : L("Объявление №\(p.id) на проверке", "№\(p.id) эълон текширувда"), systemImage: "checkmark.circle")
        } description: {
            Text(p.unpaid != true ? L("Администратор проверит его и опубликует. Мы напишем вам в Telegram.", "Администратор уни текшириб, жойлайди. Сизга Telegram’да ёзамиз.") : Placed.bill(p.billed == true))
        } actions: { Button(L("Готово", "Тайёр")) { dismiss() }.buttonStyle(MainButton()) }
    }
}

private extension UIImage {
    /// A screenshot is a heavy PNG: sent as a JPEG no wider than 1600 px it reads the same. White under anything transparent.
    func forUpload() -> Data? {
        let w = size.width * scale, h = size.height * scale
        guard w > 0, h > 0 else { return nil }
        let k = min(1, 1600 / w, 4800 / h), box = CGSize(width: (w * k).rounded(), height: (h * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1; format.opaque = true
        return UIGraphicsImageRenderer(size: box, format: format).jpegData(withCompressionQuality: 0.9) { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: box))
            draw(in: CGRect(origin: .zero, size: box))
        }
    }
}

/// The ways to the form: «+» and the banner, over the person's own memberships and listings.
struct SellBanner: View {
    var plus = false
    @Environment(Account.self) private var account
    @State private var selling = false
    var body: some View {
        Group {
            if plus { RoundButton(icon: "plus", name: L("Продать абонемент", "Абонемент сотиш"), action: open) } else { banner }
        }
        .sheet(isPresented: $selling, onDismiss: { Task { try? await account.loadMine() } }) { SellView().font(.app(.body)) }
    }
    private func open() { if account.signedIn { selling = true } else { account.askLogin = true } }
    private var banner: some View {
        Button(action: open) {
            Banner(title: L("Продать абонемент", "Абонемент сотиш"), text: L("Клуб, срок, заморозка, скриншот и цена", "Клуб, муддат, музлатиш, скриншот ва нарх")) {
                Image(systemName: "tag").font(.system(size: 22, weight: .medium))
            }
        }.buttonStyle(.plain)
    }
}
