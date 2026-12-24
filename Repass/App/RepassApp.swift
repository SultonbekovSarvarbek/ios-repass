import SwiftUI

@main
struct RepassApp: App {
    @State private var store = Store()
    @State private var passes = Passes()
    @AppStorage("lang") private var lang = Lang.initial

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(lang) // the texts are read while drawing: a new language draws everything again
                .environment(store)
                .environment(passes)
                .environment(\.locale, Locale(identifier: lang == "uz" ? "uz_Cyrl_UZ" : "ru_RU"))
                .tint(.accent)
        }
    }
}

struct RootView: View {
    enum Tab: String { case catalog, food, mine, more }
    @State private var tab = Tab(rawValue: UserDefaults.standard.string(forKey: "startTab") ?? "") ?? .catalog

    var body: some View {
        TabView(selection: $tab) {
            CatalogView().tabItem { Label(L("Абонементы", "Абонементлар"), systemImage: "ticket") }.tag(Tab.catalog)
            FoodView().tabItem { Label(L("Питание", "Овқатланиш"), systemImage: "fork.knife") }.tag(Tab.food)
            PassesView().tabItem { Label(L("Мои", "Менинг"), systemImage: "calendar") }.tag(Tab.mine)
            MoreView().tabItem { Label(L("Ещё", "Яна"), systemImage: "ellipsis") }.tag(Tab.more)
        }
    }
}
