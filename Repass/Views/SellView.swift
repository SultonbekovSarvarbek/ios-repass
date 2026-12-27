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
    @State private var freeze: Int?
    @State private var bonus: Int?
    @State private var price: Int?
    @State private var installment = false
    @State private var text = ""
    @State private var name = ""
    @State private var phone = ""
    @State private var accepted = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var shots: [Shot] = []
    @State private var loadingShots = false
    @State private var filled: [String] = []
    @State private var reads: [Uploaded.Read] = []
    @State private var advice: Advice?
    @State private var ready = false
    @State private var confirming = false
    @State private var leaving = false
    @State private var sent: Placed?
    @State private var work = Work()

    private struct Shot: Identifiable { let id = UUID(); let image: UIImage; let upload: Uploaded }

    private var rules: SellRules? { account.me?.sell }
    private var fit: Bool { club == "1fit" }
    private var percent: Int { rules?.commission ?? 0 }
    private var auto: Bool { fit && rules?.autoPrice == true && advice != nil }
    /// What buyers see and what the seller gets.
    private var shown: Int { auto ? advice!.recommended : rules?.shown(price ?? 0) ?? price ?? 0 }
    private var own: Int { auto ? shown * 100 / (100 + percent) : price ?? 0 }
    /// The last day the buyer gets: 1Fit's bonus days come after the date on the card.
    private var lastDay: Date? { end.flatMap { Day.calendar.date(byAdding: .day, value: fit ? min(bonus ?? 0, 365) : 0, to: $0) } }
    private var touched: Bool { !club.isEmpty || !shots.isEmpty || end != nil || price != nil || !text.isEmpty }
    private var live: OwnListing? {
        guard let max = rules?.max, max > 0 else { return nil }
        let live = account.mine.filter { $0.live == true }
        return live.count >= max ? live.first : nil
    }
    /// The first thing still missing, said under the button.
    private var missing: String? {
        if club.isEmpty { return L("Выберите клуб.", "Клубни танланг.") }
        if rules?.shotRequired == true && shots.isEmpty { return L("Прикрепите скриншот абонемента.", "Абонемент скриншотини бириктиринг.") }
        if city.isEmpty { return L("Выберите город.", "Шаҳарни танланг.") }
        if end == nil { return L("Укажите, до какого числа действует абонемент.", "Абонемент қайси кунгача амал қилишини кўрсатинг.") }
        if hasFreeze && !(1...365).contains(freeze ?? 0) { return L("Укажите дни заморозки: от 1 до 365.", "Музлатиш кунларини кўрсатинг: 1 дан 365 гача.") }
        if fit && !(0...365).contains(bonus ?? 0) { return L("Бонусных дней может быть от 0 до 365.", "Бонус кунлар 0 дан 365 гача бўлади.") }
        if own <= 0 { return L("Укажите цену.", "Нархни кўрсатинг.") }
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return L("Укажите имя.", "Исмингизни ёзинг.") }
        if phone.filter(\.isNumber).count < 9 { return L("Укажите телефон.", "Телефон рақамингизни ёзинг.") }
        if !accepted { return L("Отметьте согласие с офертой.", "Офертага розилигингизни белгиланг.") }
        return nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let sent { done(sent) }
                else if account.me?.apple == true {
                    ContentUnavailableView(L("Нужен вход через Telegram", "Telegram орқали кириш керак"), systemImage: "paperplane", description: Text(L("Вы вошли через Apple. Чтобы продать абонемент, выйдите в «Ещё» → «Аккаунт» и войдите через Telegram: туда приходят счёт за размещение и сообщения о проверке.", "Сиз Apple орқали киргансиз. Абонемент сотиш учун «Яна» → «Аккаунт» бўлимида чиқиб, Telegram орқали киринг: жойлаш ҳисоби ва текширув хабарлари ўша ерга келади.")))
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
        Form {
            if let fee = rules?.fee, fee > 0 {
                Section { Label(L("Размещение стоит \(sum(fee)), один раз. Счёт придёт в чат с ботом Repass в Telegram после отправки формы.", "Жойлаш нархи \(sum(fee)), бир марта. Форма юборилгач, ҳисоб Telegram’даги Repass боти чатига келади."), systemImage: "info.circle").font(.app(.subheadline)) }
            }
            Section(L("Клуб", "Клуб")) {
                ForEach(Names.clubOrder, id: \.self) { code in
                    Button { club = code; if fit { reads.forEach { apply($0) }; reads = [] } } label: {
                        HStack { ClubTag(club: code); Spacer(); if club == code { Image(systemName: "checkmark").fontWeight(.semibold) } }.contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityAddTraits(club == code ? .isSelected : [])
                }
            }
            shotSection
            Section {
                Picker(L("Город", "Шаҳар"), selection: $city) {
                    Text(L("Выберите", "Танланг")).tag("")
                    ForEach((rules?.cities ?? []).sorted { Names.city($0) < Names.city($1) }, id: \.self) { Text(Names.city($0)).tag($0) }
                }
                if let end {
                    DatePicker(L("Действует до", "Амал қилади"), selection: Binding { end } set: { self.end = $0 }, in: Date.now..., displayedComponents: .date)
                        .environment(\.timeZone, Day.calendar.timeZone).environment(\.calendar, Day.calendar)
                } else {
                    Button(L("Указать дату окончания", "Тугаш санасини кўрсатиш")) { end = Day.calendar.date(byAdding: .month, value: 6, to: .now) }
                }
            } footer: {
                if filled.contains("end") { Text(L("Дату прочитали со скриншота. Проверьте её.", "Сана скриншотдан ўқилди. Текширинг.")) }
            }
            Section {
                Toggle(L("Остались дни заморозки", "Музлатиш кунлари қолган"), isOn: $hasFreeze)
                if hasFreeze { number(L("Сколько дней", "Неча кун"), $freeze, "20") }
                if fit { number(L("Бонусные дни 1Fit", "1Fit бонус кунлари"), $bonus, "0") }
            } footer: {
                if fit { Text(L("Плашка «Бонусные дни» на карточке 1Fit. Нет: оставьте пустым.", "1Fit карточкасидаги «Бонус кунлар». Йўқ бўлса, бўш қолдиринг.")) }
            }
            priceSection
            Section {
                TextField(L("Без телефонов, @username и ссылок", "Телефон, @username ва ҳаволаларсиз"), text: $text, axis: .vertical).lineLimit(3...8)
                    .onChange(of: text) { if let max = rules?.descMax, text.count > max { text = String(text.prefix(max)) } }
            } header: { Text(L("Описание (необязательно)", "Тавсиф (ихтиёрий)")) }
            Section {
                TextField(L("Имя", "Исм"), text: $name).textContentType(.name)
                TextField("+998 90 123 45 67", text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
            } header: { Text(L("Контакты для покупателей", "Харидорлар учун контактлар")) } footer: {
                Text(account.me?.username.isEmpty == false ? L("Их увидят в объявлении вместе с вашим Telegram: @\(account.me!.username).", "Улар эълонда Telegram’ингиз билан кўринади: @\(account.me!.username).") : L("Их увидят в объявлении. У вас нет @username, поэтому покупатели смогут только позвонить.", "Улар эълонда кўринади. Сизда @username йўқ, шунинг учун харидорлар фақат қўнғироқ қила олади."))
            }
            Section {
                Toggle(L("Принимаю оферту и соглашение", "Оферта ва келишувни қабул қиламан"), isOn: $accepted)
                if percent > 0 { Text(L("Комиссия Repass \(percent)% добавляется к моей цене сверху: в безопасной сделке через Repass её платит покупатель.", "Repass комиссияси \(percent)% нархим устига қўшилади: Repass орқали хавфсиз битимда уни харидор тўлайди.")).font(.app(.footnote)).foregroundStyle(Color.hint) }
                Link(L("Оферта", "Оферта"), destination: Links.offer)
                Link(L("Пользовательское соглашение", "Фойдаланувчи келишуви"), destination: Links.terms)
            }
            Section {
                Button(L("Отправить", "Юбориш")) { confirming = true }.buttonStyle(MainButton())
                    .disabled(missing != nil || loadingShots).opacity(missing == nil && !loadingShots ? 1 : 0.4)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            } footer: { if let missing { Text(missing) } }
        }
        .scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively)
        .task(id: "\(club) \(end.map(Day.code) ?? "") \(bonus ?? 0)") {
            guard fit, let end else { advice = nil; return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let fresh = try? await account.advice(end: end, bonus: bonus ?? 0)
            if !Task.isCancelled { advice = fresh ?? nil }
        }
        .alert(L("Всё верно?", "Ҳаммаси тўғрими?"), isPresented: $confirming) {
            Button(L("Отправить", "Юбориш")) { submit() }
            Button(L("Исправить", "Тузатиш"), role: .cancel) {}
        } message: { Text(summary) }
    }

    private var shotSection: some View {
        Section {
            if !shots.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(shots) { shot in
                            Image(uiImage: shot.image).resizable().scaledToFill().frame(width: 84, height: 120).clipShape(.rect(cornerRadius: 12))
                                .overlay(alignment: .topTrailing) {
                                    Button { shots.removeAll { $0.id == shot.id } } label: {
                                        Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white, Color.ink).padding(4)
                                    }.buttonStyle(.plain).accessibilityLabel(L("Убрать скриншот", "Скриншотни олиб ташлаш"))
                                }
                        }
                    }.padding(.vertical, 4)
                }.scrollIndicators(.hidden)
            }
            if loadingShots { HStack(spacing: 10) { ProgressView(); Text(L("Загружаем и читаем…", "Юклаб, ўқияпмиз…")).foregroundStyle(Color.hint) } }
            else if shots.count < Self.maxShots {
                PhotosPicker(selection: $picked, maxSelectionCount: Self.maxShots - shots.count, matching: .images) { Label(L("Прикрепить скриншот", "Скриншот бириктириш"), systemImage: "photo.badge.plus") }
            }
        } header: { Text(L("Скриншоты абонемента (\(shots.count)/\(Self.maxShots))", "Абонемент скриншотлари (\(shots.count)/\(Self.maxShots))")) } footer: {
            Text((rules?.shotRequired == true ? L("Обязательно. ", "Мажбурий. ") : "") + L("Карточка из приложения клуба с датой окончания и днями заморозки. Её видит только администратор.", "Клуб иловасидаги тугаш санаси ва музлатиш кунлари кўринган карточка. Уни фақат администратор кўради."))
        }
        .onChange(of: picked) { if !picked.isEmpty { let items = picked; picked = []; upload(items) } }
    }

    private var priceSection: some View {
        Section {
            if auto { Text(sum(shown)).font(.title2.bold()) } else { TextField("2 000 000", value: $price, format: .number.locale(Locale(identifier: "ru_RU"))).keyboardType(.numberPad).font(.title2.bold()) }
            if let advice, !auto, let good = rules?.own(of: advice.recommended) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Рекомендуем \(sum(good))", "Тавсия: \(sum(good))")).font(.app(.subheadline).weight(.semibold))
                        if advice.saving > 0 { Text(L("На \(advice.saving)% дешевле, чем в 1Fit", "1Fit’дагидан \(advice.saving)% арзон")).font(.app(.footnote)).foregroundStyle(Color.hint) }
                    }
                    Spacer()
                    Button(L("Поставить", "Қўйиш")) { price = good }.buttonStyle(.bordered)
                }
            }
            if percent > 0 && own > 0 {
                LabeledContent(L("Покупатели увидят", "Харидорлар кўради"), value: sum(shown))
                LabeledContent(L("Вы получите", "Сиз оласиз"), value: sum(own)).fontWeight(.semibold)
            }
            Picker(L("Оплата", "Тўлов"), selection: $installment) { Text(L("Сразу", "Бирдан")).tag(false); Text(L("Можно в рассрочку", "Бўлиб тўлаш мумкин")).tag(true) }
        } header: { Text(auto ? L("Цена, сум", "Нарх, сўм") : L("Сколько вы хотите получить, сум", "Қанча олмоқчисиз, сўм")) } footer: {
            let fee = rules?.installmentFee ?? 0
            Text((auto ? L("Цена рассчитана по ценам 1Fit и оставшимся дням и каждый день немного снижается. ", "Нарх 1Fit нархлари ва қолган кунлар бўйича ҳисобланган, ҳар куни бироз пасаяди. ") : "")
                + (percent > 0 ? L("Комиссия Repass \(percent)% уже в цене для покупателя. Её берут только в безопасной сделке. ", "Repass комиссияси \(percent)% харидор кўрадиган нархда. У фақат хавфсиз битимда олинади. ") : "")
                + (installment && percent > 0 ? L("В рассрочку вместо неё покупатель сразу платит Repass \(sum(fee)). ", "Бўлиб тўлашда унинг ўрнига харидор Repass’га дарҳол \(sum(fee)) тўлайди. ") : "")
                + (installment ? L("Покупатель платит вам частями, каждый оставшийся месяц. Рассрочка доступна, если осталось от 2 месяцев.", "Харидор сизга ҳар ой бўлиб тўлайди. Камида 2 ой қолган бўлса, ишлайди.") : L("Полная цена за весь оставшийся срок.", "Қолган бутун муддат учун тўлиқ нарх.")))
        }
    }

    private func number(_ title: String, _ value: Binding<Int?>, _ hint: String) -> some View {
        LabeledContent(title) { TextField(hint, value: value, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityLabel(title) }
    }

    private var summary: String {
        var lines = ["\(Names.club(club)) · \(Names.city(city))"]
        if let lastDay { lines.append(L("Покупатель получит срок до \(Day.text(lastDay))", "Харидор \(Day.text(lastDay)) гача муддат олади")) }
        lines.append(L("Заморозка: ", "Музлатиш: ") + (hasFreeze ? L("\(freeze ?? 0) дн.", "\(freeze ?? 0) кун") : L("нет", "йўқ")))
        lines.append(L("Покупатели увидят: ", "Харидорлар кўради: ") + sum(shown))
        if percent > 0 { lines.append(L("Вы получите: ", "Сиз оласиз: ") + sum(own)) }
        lines.append("\(name), \(phone)")
        return lines.joined(separator: "\n")
    }

    private func upload(_ items: [PhotosPickerItem]) {
        loadingShots = true
        Task {
            for item in items {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let jpeg = image.forUpload() else {
                        throw Failure(status: 0, code: "photo", message: L("Не удалось открыть изображение. Выберите другое.", "Расмни очиб бўлмади. Бошқасини танланг."))
                    }
                    let up = try await account.upload(screenshot: jpeg)
                    shots.append(Shot(image: image, upload: up))
                    apply(up.read)
                } catch { if !(error is CancellationError) { work.problem = error.localizedDescription } }
            }
            loadingShots = false
        }
    }
    /// What the server read off the card fills only what is still empty.
    private func apply(_ read: Uploaded.Read?) {
        guard let read else { return }
        guard fit else { reads.append(read); return } // it reads 1Fit's card only: kept until that club is picked
        if end == nil, let day = Day.parse(read.endDate) { end = day; filled.append("end") }
        if !hasFreeze, let n = read.freezeDays, n > 0 { hasFreeze = true; freeze = n }
        if bonus == nil, let n = read.bonusDays, n > 0 { bonus = n }
    }

    private func submit() {
        guard missing == nil, let end else { return }
        work.run {
            sent = try await account.place([
                "kind": "membership", "club": club, "city": city, "end_date": Day.code(end), "freeze_days": hasFreeze ? freeze ?? 0 : 0,
                "bonus_days": fit ? bonus ?? 0 : 0, "price": own, "installment": installment, "description": text, "name": name, "phone": phone,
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

/// The way to the form, over the person's own memberships and listings.
struct SellBanner: View {
    @Environment(Account.self) private var account
    @State private var selling = false
    var body: some View {
        if account.me == nil || account.me?.sell != nil { // signed in to a server from before the form: nothing to open
            Button { if account.signedIn { selling = true } else { account.askLogin = true } } label: {
                Banner(title: L("Продать абонемент", "Абонемент сотиш"), text: L("Клуб, срок, заморозка, скриншот и цена", "Клуб, муддат, музлатиш, скриншот ва нарх")) {
                    Image(systemName: "tag").font(.system(size: 22, weight: .medium))
                }
            }.buttonStyle(.plain)
            .sheet(isPresented: $selling, onDismiss: { Task { try? await account.loadMine() } }) { SellView().font(.app(.body)) }
        }
    }
}
