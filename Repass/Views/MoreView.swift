import SwiftUI

struct MoreView: View {
    @Environment(Store.self) private var store
    @Environment(Account.self) private var account
    @AppStorage("lang") private var lang = Lang.initial
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image("Mark").resizable().scaledToFit().frame(width: 52, height: 46).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Repass").font(.display(.title3))
                            Text(L("Абонементы и питание для тренировок", "Машғулотлар учун абонемент ва овқат")).font(.subheadline).foregroundStyle(Color.hint)
                        }
                    }
                    Picker(L("Язык", "Тил"), selection: $lang) { Text("Русский").tag("ru"); Text("Ўзбекча").tag("uz") }
                }.listRowBackground(Color.surface)
                Section {
                    if account.signedIn {
                        NavigationLink { ProfileView() } label: {
                            Label { VStack(alignment: .leading, spacing: 2) {
                                Text(account.me?.name.isEmpty == false ? account.me!.name : L("Аккаунт", "Аккаунт"))
                                Text(account.me?.username.isEmpty == false ? "@" + account.me!.username : L("Контакты, выход, удаление", "Контактлар, чиқиш, ўчириш")).font(.footnote).foregroundStyle(Color.hint)
                            } } icon: { Image(systemName: "person.crop.circle") }
                        }
                        if account.me?.apple == false { NavigationLink { MyListingsView() } label: { Label(L("Мои объявления", "Эълонларим"), systemImage: "ticket") } }
                    } else {
                        Button { account.askLogin = true } label: { Label(L("Войти", "Кириш"), systemImage: "person.crop.circle") }
                    }
                    NavigationLink { AlertsView() } label: { Label(L("Уведомления о новых", "Янгилари ҳақида хабар"), systemImage: "bell") }
                }.listRowBackground(Color.surface).foregroundStyle(Color.primary)
                Section {
                    NavigationLink { SafeDealView() } label: { Label(L("Безопасная сделка", "Хавфсиз битим"), systemImage: "checkmark.shield") }
                    Link(destination: Links.support) { Label(L("Написать в поддержку", "Қўллаб-қувватлашга ёзиш"), systemImage: "message") }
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
            .scrollContentBackground(.hidden).background(Color.page).navigationTitle(L("Ещё", "Яна"))
        }
    }
}

struct SafeDealView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Repass хранит деньги покупателя, пока абонемент не станет его.", "Абонемент харидорники бўлгунча унинг пулини Repass сақлаб туради.")).foregroundStyle(Color.hint)
                Steps(items: [
                    L("Покупатель и продавец договариваются о цене в приложении или в боте.", "Харидор ва сотувчи иловада ёки ботда нархни келишади."),
                    L("Покупатель переводит деньги оператору Repass, а не продавцу.", "Харидор пулни сотувчига эмас, Repass операторига ўтказади."),
                    L("Продавец переоформляет абонемент по правилам клуба.", "Сотувчи абонементни клуб қоидалари бўйича қайта расмийлаштиради."),
                    L("Оператор передаёт деньги продавцу.", "Оператор пулни сотувчига беради."),
                ])
                Text(L("Если переоформить не получилось, оператор вернёт покупателю всю сумму.", "Қайта расмийлаштириб бўлмаса, оператор харидорга бутун суммани қайтаради."))
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 20))
            }.padding(16)
        }.background(Color.page).navigationTitle(L("Безопасная сделка", "Хавфсиз битим")).navigationBarTitleDisplayMode(.inline)
    }
}
