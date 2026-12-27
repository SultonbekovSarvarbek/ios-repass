import SwiftUI

struct MoreView: View {
    @Environment(Store.self) private var store
    @Environment(Account.self) private var account
    @AppStorage("lang") private var lang = Lang.initial
    var body: some View {
        NavigationStack {
            List {
                Section { BrandBar {}; PageTitle(L("Ещё", "Яна")) }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                Section {
                    Picker(L("Язык", "Тил"), selection: $lang) { Text("Русский").tag("ru"); Text("Ўзбекча").tag("uz") }
                }.listRowBackground(Color.surface)
                Section {
                    if account.signedIn {
                        NavigationLink { ProfileView() } label: {
                            Label { VStack(alignment: .leading, spacing: 2) {
                                Text(account.me?.name.isEmpty == false ? account.me!.name : L("Аккаунт", "Аккаунт"))
                                Text(account.me?.username.isEmpty == false ? "@" + account.me!.username : L("Контакты, выход, удаление", "Контактлар, чиқиш, ўчириш")).font(.app(.footnote)).foregroundStyle(Color.hint)
                            } } icon: { Image(systemName: "person.crop.circle") }
                        }
                        if account.me?.apple == false { NavigationLink { MyListingsView() } label: { Label(L("Мои объявления", "Эълонларим"), systemImage: "ticket") } }
                    } else {
                        Button { account.askLogin = true } label: { Label(L("Войти", "Кириш"), systemImage: "person.crop.circle") }
                    }
                    NavigationLink { AlertsView() } label: { Label(L("Уведомления о новых", "Янгилари ҳақида хабар"), systemImage: "bell") }
                }.listRowBackground(Color.surface).foregroundStyle(Color.primary)
                Section { // the list cuts the corners of a section's first and last rows: the outlined card stays between
                    SectionTitle(L("Питание", "Овқатланиш")).padding(.bottom, 12)
                    FoodPromo()
                    SectionTitle(L("Как это работает", "Бу қандай ишлайди")).padding(.top, 8).padding(.bottom, 12)
                    Steps(items: [
                        L("Продавец заполняет объявление в приложении или в Telegram-боте Repass.", "Сотувчи эълонни иловада ёки Repass Telegram-ботида тўлдиради."),
                        L("Администратор проверяет и публикует его.", "Администратор уни текширади ва жойлайди."),
                        L("Покупатель выбирает абонемент и предлагает цену или пишет продавцу.", "Харидор абонементни танлайди, нарх таклиф қилади ёки сотувчига ёзади."),
                        L("Стороны договариваются. Безопаснее через Repass: деньги держит оператор.", "Томонлар келишади. Repass орқали хавфсизроқ: пул операторда туради."),
                        L("Напрямую платите продавцу только после того, как абонемент переоформлен на вас.", "Тўғридан-тўғри битимда сотувчига фақат абонемент номингизга ўтказилгандан кейин тўланг."),
                        L("Абонемент переоформляется в клубе или в приложении 1Fit по правилам клуба.", "Абонемент клубда ёки 1Fit иловасида клуб қоидалари бўйича қайта расмийлаштирилади."),
                    ])
                }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                Section {
                    NavigationLink { SafeDealView() } label: { Label(L("Безопасная сделка", "Хавфсиз битим"), systemImage: "checkmark.shield") }
                    Link(destination: Links.support) { Label(L("Написать в поддержку", "Қўллаб-қувватлашга ёзиш"), systemImage: "message") }
                    Link(destination: Links.group) { Label(L("Группа Repass в Telegram", "Repass гуруҳи Telegram'да"), systemImage: "person.2") }
                    Link(destination: Links.offer) { Label(L("Публичная оферта", "Оммавий оферта"), systemImage: "doc.plaintext") }
                    Link(destination: Links.terms) { Label(L("Пользовательское соглашение", "Фойдаланувчи келишуви"), systemImage: "doc.text") }
                    Link(destination: Links.privacy) { Label(L("Политика конфиденциальности", "Махфийлик сиёсати"), systemImage: "hand.raised") }
                    if !store.hidden.isEmpty {
                        Button { store.showHidden() } label: { Label(L("Вернуть скрытые объявления (\(store.hidden.count))", "Яширилган эълонларни қайтариш (\(store.hidden.count))"), systemImage: "eye") }
                    }
                }.listRowBackground(Color.surface).foregroundStyle(Color.primary)
                Section {} footer: {
                    Text(L("Repass — независимый сервис и не связан с клубами, абонементы которых здесь размещены.", "Repass мустақил хизмат бўлиб, абонементлари бу ерда жойланган клублар билан боғлиқ эмас."))
                }
            }
            .listSectionSpacing(12).contentMargins(.top, 0, for: .scrollContent).contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollContentBackground(.hidden).mainPage()
        }
    }
}

struct SafeDealView: View {
    @Environment(Account.self) private var account
    @Environment(\.mainTab) private var tab
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Покупаете абонемент у незнакомого человека? Repass хранит ваши деньги, пока абонемент не станет вашим.", "Абонементни нотаниш одамдан оляпсизми? Абонемент сизники бўлгунча пулингизни Repass сақлаб туради.")).foregroundStyle(Color.hint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Что мы гарантируем", "Нимага кафолат берамиз")).font(.app(.headline))
                    Text(L("Продавец получит деньги только после того, как абонемент переоформят на вас. Если переоформить не получится, вернём всю сумму.", "Сотувчи пулни фақат абонемент сизнинг номингизга ўтказилгандан кейин олади. Қайта расмийлаштириб бўлмаса, бутун суммани қайтарамиз.")).font(.app(.subheadline))
                }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
                SectionTitle(L("Как проходит сделка", "Битим қандай ўтади"))
                Steps(items: [
                    L("Вы выбираете абонемент, договариваетесь с продавцом о цене и начинаете безопасную сделку.", "Сиз абонементни танлайсиз, сотувчи билан нархни келишасиз ва хавфсиз битимни бошлайсиз."),
                    L("Продавец подтверждает сделку. Объявление на это время скрывается из каталога.", "Сотувчи битимни тасдиқлайди. Шу вақтда эълон каталогдан яширилади."),
                    L("Вы переводите деньги оператору Repass, а не продавцу.", "Сиз пулни сотувчига эмас, Repass операторига ўтказасиз."),
                    L("Продавец переоформляет абонемент на вас по правилам клуба.", "Сотувчи абонементни клуб қоидалари бўйича номингизга ўтказади."),
                    L("Оператор передаёт деньги продавцу.", "Оператор пулни сотувчига беради."),
                ])
                if let fee = account.me?.safeFee {
                    SectionTitle(L("Сколько стоит", "Нархи қанча"))
                    note(fee > 0 ? L("Сбор Repass — \(sum(fee)). Его платит покупатель сверху цены. Если сделка не состоится, сбор тоже вернём.", "Repass йиғими — \(sum(fee)). Уни харидор нарх устига тўлайди. Битим амалга ошмаса, йиғимни ҳам қайтарамиз.") : L("Для покупателя бесплатно.", "Харидор учун бепул."))
                }
                SectionTitle(L("А если напрямую?", "Тўғридан-тўғри олсам-чи?"))
                note(L("Можно договориться с продавцом и без нас, но в прямой сделке Repass не участвует и деньги вернуть не сможет. Не платите, пока абонемент не переоформлен на вас.", "Сотувчи билан бизсиз ҳам келишиш мумкин, лекин тўғридан-тўғри битимда Repass қатнашмайди ва пулни қайтара олмайди. Абонемент номингизга ўтказилмагунча пул тўламанг."))
                Button(L("Выбрать абонемент", "Абонемент танлаш")) { dismiss(); tab.wrappedValue = .catalog }.buttonStyle(MainButton()).padding(.top, 8)
            }.padding(16)
        }.background(Color.page).navigationTitle(L("Безопасная сделка", "Хавфсиз битим")).navigationBarTitleDisplayMode(.inline)
    }
    private func note(_ text: String) -> some View { Text(text).font(.app(.subheadline)).foregroundStyle(Color.hint).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
}
