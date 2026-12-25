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
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if !loaded { ProgressView().padding(.top, 80) }
                else if account.mine.isEmpty {
                    ContentUnavailableView(L("Объявлений пока нет", "Ҳозирча эълон йўқ"), systemImage: "ticket",
                                           description: Text(L("Разместить абонемент можно в Telegram-боте Repass.", "Абонементни Repass Telegram-ботида жойлаш мумкин."))).padding(.top, 40)
                }
                ForEach(account.mine) { x in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack { ClubTag(club: x.club); Spacer(); Badge(text: Self.status(x.status), lime: x.status == "approved") }
                        Text(sum(x.price)).font(.display(.title3))
                        Text("№\(x.id) · \(Names.city(x.city))" + (Day.parse(x.endDate).map { L(" · до \(Day.text($0))", " · \(Day.text($0)) гача") } ?? "")).font(.app(.footnote)).foregroundStyle(Color.hint)
                        if let r = x.rejectReason, !r.isEmpty { Text(r).font(.app(.subheadline)) }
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
        .task { do { try await account.loadMine() } catch { if !(error is CancellationError) { work.problem = error.localizedDescription } }; loaded = true }
        .confirmationDialog(asked?.action == "sold" ? L("Абонемент продан? Объявление уйдёт из каталога.", "Абонемент сотилдими? Эълон каталогдан олинади.") : L("Снять объявление с продажи?", "Эълон сотувдан олинсинми?"),
                            isPresented: Binding { asked != nil } set: { if !$0 { asked = nil } }, titleVisibility: .visible, presenting: asked) { a in
            Button(a.action == "sold" ? L("Да, продан", "Ҳа, сотилди") : L("Снять", "Олиб ташлаш"), role: a.action == "sold" ? nil : .destructive) { work.run { try await account.own(a.id, a.action) } }
        }
    }
    private static func status(_ s: String) -> String {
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
