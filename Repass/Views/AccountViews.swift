import SwiftUI

/// «Tell me when one appears»: a push when a membership that fits is published.
struct AlertsView: View {
    @Environment(Account.self) private var account
    @State private var club = ""
    @State private var city = ""
    @State private var price: Int?
    @State private var work = Work()
    var body: some View {
        List {
            if !account.signedIn {
                NeedLogin(title: L("Уведомим о новых", "Янгиларидан хабар берамиз"), icon: "bell", text: L("Войдите и выберите клуб, город и цену. Пришлём уведомление, когда появится подходящий абонемент.", "Кириб, клуб, шаҳар ва нархни танланг. Мос абонемент чиқса, билдиришнома юборамиз.")).listRowBackground(Color.clear)
            } else {
                if account.pushDenied {
                    Section { Link(destination: URL(string: UIApplication.openSettingsURLString)!) { Label(L("Включите уведомления в настройках iPhone", "iPhone созламаларида билдиришномаларни ёқинг"), systemImage: "bell.slash") } }
                }
                if !account.alerts.isEmpty {
                    Section(L("Вы ждёте", "Сиз кутяпсиз")) {
                        ForEach(account.alerts) { a in
                            VStack(alignment: .leading, spacing: 2) {
                                Text([a.club.isEmpty ? L("Любой клуб", "Исталган клуб") : Names.club(a.club), a.city.isEmpty ? L("любой город", "исталган шаҳар") : Names.city(a.city)].joined(separator: " · "))
                                Text(a.maxPrice.map { L("до \(sum($0))", "\(sum($0)) гача") } ?? L("любая цена", "исталган нарх")).font(.app(.subheadline)).foregroundStyle(Color.hint)
                            }
                            .swipeActions { Button(L("Удалить", "Ўчириш"), role: .destructive) { work.run { try await account.removeAlert(a.id) } } }
                        }
                    }
                }
                Section {
                    Picker(L("Клуб", "Клуб"), selection: $club) { Text(L("Любой", "Исталган")).tag(""); ForEach(Names.clubOrder, id: \.self) { Text(Names.club($0)).tag($0) } }
                    Picker(L("Город", "Шаҳар"), selection: $city) { Text(L("Любой", "Исталган")).tag(""); ForEach(Names.cityCodes, id: \.self) { Text(Names.city($0)).tag($0) } }
                    TextField(L("Цена до, сум (необязательно)", "Нарх, сўмгача (ихтиёрий)"), value: $price, format: .number).keyboardType(.numberPad)
                    Button(L("Уведомить меня", "Менга хабар беринг")) { work.run { try await account.addAlert(club: club, city: city, maxPrice: price); price = nil } }
                } header: { Text(L("Новый абонемент", "Янги абонемент")) } footer: { Text(L("Чтобы удалить подписку, смахните её влево.", "Обунани ўчириш учун уни чапга суринг.")) }
            }
        }
        .scrollContentBackground(.hidden).background(Color.page)
        .navigationTitle(L("Уведомления", "Билдиришномалар")).navigationBarTitleDisplayMode(.inline)
        .working(work)
        .task(id: account.signedIn) { if account.signedIn { do { try await account.loadAlerts() } catch { if !(error is CancellationError) { work.problem = error.localizedDescription } } } }
    }
}

struct MyListingsView: View {
    @Environment(Account.self) private var account
    @State private var work = Work()
    @State private var loaded = false
    @State private var asked: (id: Int, action: String)?
    @State private var changing: OwnListing?
    @State private var billed: String?
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if loaded { SellBanner() }
                if !loaded { ProgressView().padding(.top, 80) }
                else if account.mine.isEmpty {
                    ContentUnavailableView(L("Объявлений пока нет", "Ҳозирча эълон йўқ"), systemImage: "ticket",
                                           description: Text(L("Заполните форму, и после проверки покупатели увидят ваш абонемент.", "Формани тўлдиринг, текширувдан кейин харидорлар абонементингизни кўради."))).padding(.top, 40)
                }
                ForEach(account.mine) { x in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack { ClubTag(club: x.club); Spacer(); Badge(text: Self.status(x.status), lime: x.status == "approved") }
                        Text(sum(x.price)).font(.display(.title3))
                        Text("№\(x.id) · \(Names.city(x.city))" + (Day.parse(x.endDate).map { L(" · до \(Day.text($0))", " · \(Day.text($0)) гача") } ?? "")).font(.app(.footnote)).foregroundStyle(Color.hint)
                        if let r = x.rejectReason, !r.isEmpty { Text(r).font(.app(.subheadline)) }
                        if x.status == "unpaid" {
                            Text(L("Уйдёт на проверку после оплаты. Счёт в чате с ботом Repass в Telegram.", "Тўловдан кейин текширувга кетади. Ҳисоб Telegram’даги Repass боти чатида.")).font(.app(.subheadline))
                            if x.canPay == true {
                                Button(L("Прислать счёт ещё раз", "Ҳисобни қайта юбориш")) { work.run { billed = Placed.bill((try await account.billAgain(x.id)).billed == true) } }
                                    .font(.app(.subheadline).weight(.semibold)).padding(.top, 2)
                            }
                        }
                        if x.canChange {
                            Button(L("Изменить срок, заморозку, описание", "Муддат, музлатиш, тавсифни ўзгартириш")) { changing = x }
                                .font(.app(.subheadline).weight(.semibold)).padding(.top, 2)
                        }
                        if x.canSold || x.canWithdraw {
                            HStack {
                                if x.canSold { Button(L("Продано", "Сотилди")) { asked = (x.id, "sold") } }
                                Spacer()
                                if x.canWithdraw { Button(L("Снять", "Олиб ташлаш"), role: .destructive) { asked = (x.id, "withdraw") } }
                            }.font(.app(.subheadline).weight(.semibold)).padding(.top, 2)
                        }
                    }.card()
                }
            }.frame(maxWidth: .infinity).padding(16)
        }
        .background(Color.page).navigationTitle(L("Мои объявления", "Эълонларим")).navigationBarTitleDisplayMode(.inline)
        .working(work)
        .refreshable { try? await account.loadMine() }
        .sheet(item: $changing) { TermsSheet(listing: $0) }
        .alert(billed ?? "", isPresented: Binding { billed != nil } set: { if !$0 { billed = nil } }) { Button("OK") {} }
        .task { do { try await account.loadMine() } catch { if !(error is CancellationError) { work.problem = error.localizedDescription } }; loaded = true }
        .confirmationDialog(asked?.action == "sold" ? L("Абонемент продан? Объявление уйдёт из каталога.", "Абонемент сотилдими? Эълон каталогдан олинади.") : L("Снять объявление с продажи?", "Эълон сотувдан олинсинми?"),
                            isPresented: Binding { asked != nil } set: { if !$0 { asked = nil } }, titleVisibility: .visible, presenting: asked) { a in
            Button(a.action == "sold" ? L("Да, продан", "Ҳа, сотилди") : L("Снять", "Олиб ташлаш"), role: a.action == "sold" ? nil : .destructive) { work.run { try await account.own(a.id, a.action) } }
        }
    }
    static func status(_ s: String) -> String {
        switch s {
        case "unpaid": L("Не оплачено", "Тўланмаган")
        case "pending": L("На проверке", "Текширувда")
        case "approved": L("В каталоге", "Каталогда")
        case "rejected": L("Отклонено", "Рад этилган")
        case "reserved": L("Идёт сделка", "Битим кетмоқда")
        case "sold": L("Продано", "Сотилган")
        case "expired": L("Срок вышел", "Муддати ўтган")
        default: L("Снято", "Олиб ташланган")
        }
    }
}

struct TermsSheet: View {
    let listing: OwnListing
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var n: Int?
    @State private var unit: String
    @State private var freeze: Int?
    @State private var text: String
    @State private var work = Work()

    init(listing: OwnListing) {
        self.listing = listing
        _n = State(initialValue: listing.left.n > 0 ? listing.left.n : nil)
        _unit = State(initialValue: listing.left.n > 0 ? listing.left.unit : "m")
        _freeze = State(initialValue: (listing.freezeDays ?? 0) > 0 ? listing.freezeDays : nil)
        _text = State(initialValue: listing.description ?? "")
    }
    private var left: OwnListing.Left { .init(n: n ?? 0, unit: unit) }
    /// The number shown now keeps the exact date; another one is counted from today, as the server does.
    private var end: Date? {
        guard left.n > 0, left.n <= (unit == "m" ? 36 : 1000) else { return nil }
        if left == listing.left { return Day.parse(listing.endDate) }
        return Day.calendar.date(byAdding: unit == "m" ? .month : .day, value: left.n, to: .now)
    }
    private var changed: Bool { left != listing.left || (freeze ?? 0) != (listing.freezeDays ?? 0) || text != (listing.description ?? "") }
    private var ready: Bool { end != nil && (0...365).contains(freeze ?? 0) && changed }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Число", "Сон"), value: $n, format: .number.grouping(.never)).keyboardType(.numberPad).font(.title2.bold())
                    Picker(L("Единица", "Бирлик"), selection: $unit) { Text(L("месяцев", "ой")).tag("m"); Text(L("дней", "кун")).tag("d") }.pickerStyle(.segmented)
                } header: { Text(L("Сколько осталось", "Қанча қолди")) } footer: {
                    Text(end.map { L("Действует до \(Day.text($0))", "\(Day.text($0)) гача амал қилади") } ?? L("От 1 дня до 36 месяцев.", "1 кундан 36 ойгача."))
                }
                Section {
                    TextField("0", value: $freeze, format: .number.grouping(.never)).keyboardType(.numberPad)
                } header: { Text(L("Дней заморозки осталось", "Қолган музлатиш кунлари")) } footer: {
                    Text(L("До 365. Нет заморозки: оставьте пустым.", "365 гача. Музлатиш бўлмаса, бўш қолдиринг."))
                }
                Section {
                    TextField(L("Без телефонов, @username и ссылок", "Телефон, @username ва ҳаволаларсиз"), text: $text, axis: .vertical).lineLimit(4...10)
                } header: { Text(L("Описание", "Тавсиф")) } footer: {
                    Text(L("После отправки объявление скроется из каталога, пока его не проверит администратор.", "Юборилгач, администратор текширгунча эълон каталогда кўринмайди.")
                         + (listing.priceAuto == true ? "" : L(" Цена останется прежней.", " Нарх ўзгармайди.")))
                }
                Section { Button(L("Отправить на проверку", "Текширувга юбориш")) { submit() }.buttonStyle(MainButton()).disabled(!ready).opacity(ready ? 1 : 0.4).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            }
            .scrollContentBackground(.hidden).background(Color.page)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L("Изменить", "Ўзгартириш")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Отмена", "Бекор қилиш")) { dismiss() } } }
            .working(work)
        }
    }
    private func submit() {
        guard ready else { return }
        work.run {
            try await account.change(listing.id, left: left, freeze: freeze ?? 0, description: text)
            dismiss()
        }
    }
}

struct ProfileView: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""
    @State private var work = Work()
    @State private var deleting = false
    var body: some View {
        Form {
            Section {
                TextField(L("Имя", "Исм"), text: $name).textContentType(.name)
                TextField(L("Телефон", "Телефон"), text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                Button(L("Сохранить", "Сақлаш")) { work.run { try await account.saveProfile(name: name, phone: phone); dismiss() } }
            } header: { Text(L("Контакты", "Контактлар")) } footer: {
                Text(account.me?.apple == true ? L("Их увидит продавец, которому вы предложите цену.", "Уларни сиз нарх таклиф қилган сотувчи кўради.") : L("Подставятся в ваше следующее объявление или заказ.", "Кейинги эълон ёки буюртмангизга қўйилади."))
            }
            Section { Button(L("Выйти", "Чиқиш")) { work.run { await account.signOut() } } }
            Section { Button(L("Удалить аккаунт", "Аккаунтни ўчириш"), role: .destructive) { deleting = true } } footer: {
                Text(L("Удалим имя, телефон и подписки, снимем ваши объявления и отменим открытые предложения цены.", "Исм, телефон ва обуналарни ўчирамиз, эълонларингизни олиб ташлаймиз ва очиқ нарх таклифларини бекор қиламиз."))
            }
        }
        .scrollContentBackground(.hidden).background(Color.page)
        .navigationTitle(L("Аккаунт", "Аккаунт")).navigationBarTitleDisplayMode(.inline)
        .working(work)
        .onAppear { name = account.me?.name ?? ""; phone = account.me?.phone ?? "" }
        .onChange(of: account.signedIn) { if !account.signedIn { dismiss() } }
        .alert(L("Удалить аккаунт?", "Аккаунт ўчирилсинми?"), isPresented: $deleting) {
            Button(L("Удалить", "Ўчириш"), role: .destructive) { work.run { try await account.deleteAccount() } }
            Button(L("Отмена", "Бекор қилиш"), role: .cancel) {}
        } message: {
            Text(account.me?.apple == true ? L("Вернуть его будет нельзя.", "Уни қайтариб бўлмайди.") : L("Это тот же аккаунт, что и в Telegram-боте: объявления снимутся и там. Вернуть его будет нельзя.", "Бу Telegram-ботдаги аккаунтнинг ўзи: эълонлар у ердан ҳам олинади. Уни қайтариб бўлмайди."))
        }
    }
}
