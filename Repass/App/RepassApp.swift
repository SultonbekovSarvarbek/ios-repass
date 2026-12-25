import SwiftUI
import UserNotifications

@main
struct RepassApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var phase
    @State private var store = Store()
    @State private var passes = Passes()
    @State private var account = Account.shared
    @AppStorage("lang") private var lang = Lang.initial

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(lang) // the texts are read while drawing: a new language draws everything again
                .environment(store)
                .environment(passes)
                .environment(account)
                .environment(\.locale, Locale(identifier: lang == "uz" ? "uz_Cyrl_UZ" : "ru_RU"))
                .tint(.accent)
                .onOpenURL { account.open($0) }
                .task { await account.refresh(); await account.renewPushes() } // also under a system alert, when the app is not «active»
                .onChange(of: lang) { Task { await account.sendDevice() } } // pushes come in the app's language
        }
        .onChange(of: phase) { if phase == .active { Task { await account.refresh(); await account.renewPushes() } } }
    }
}

struct RootView: View {
    enum Tab: String { case catalog, food, deals, mine, more }
    @Environment(Account.self) private var account
    @State private var tab = Tab(rawValue: UserDefaults.standard.string(forKey: "startTab") ?? "") ?? .catalog

    var body: some View {
        @Bindable var account = account
        TabView(selection: $tab) {
            CatalogView().tabItem { Label(L("Абонементы", "Абонементлар"), systemImage: "ticket") }.tag(Tab.catalog)
            FoodView().tabItem { Label(L("Питание", "Овқатланиш"), systemImage: "fork.knife") }.tag(Tab.food)
            DealsView().tabItem { Label(L("Сделки", "Битимлар"), systemImage: "bubble.left.and.bubble.right") }.badge(account.waiting).tag(Tab.deals)
            PassesView().tabItem { Label(L("Мои", "Менинг"), systemImage: "calendar") }.tag(Tab.mine)
            MoreView().tabItem { Label(L("Ещё", "Яна"), systemImage: "ellipsis") }.tag(Tab.more)
        }
        .sheet(isPresented: $account.askLogin) { LoginView() }
        #if DEBUG
        .task {
            if let r = Route(UserDefaults.standard.string(forKey: "openRoute") ?? "") { account.route = r }
            if UserDefaults.standard.bool(forKey: "openLogin") { account.askLogin = true }
        }
        #endif
        .sheet(isPresented: Binding { account.route != nil } set: { if !$0 { account.route = nil } }) { if let r = account.route { RouteView(route: r).id(r) } }
    }
}

/// What a push was about, over whatever was open.
struct RouteView: View {
    let route: Route
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Group {
                switch route {
                case .offer(let id): OfferView(id: id)
                case .deal(let id): DealView(id: id)
                case .my: MyListingsView()
                case .listing(let id):
                    if let item = store.listings.first(where: { $0.id == id }) { ListingView(item: item) }
                    else if store.loaded { ContentUnavailableView(L("Абонемент уже не продаётся", "Абонемент энди сотилмаяпти"), systemImage: "ticket") }
                    else { ProgressView() }
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Закрыть", "Ёпиш")) { dismiss() } } }
        }
        .task { if case .listing = route { await store.loadCatalog() } }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        let hex = token.map { String(format: "%02x", $0) }.joined()
        Task { await Account.shared.gotDevice(hex) }
    }
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}

    /// The app is open: the news is shown all the same, and the lists are read again.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await Account.shared.refresh()
        return [.banner, .sound, .list]
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let link = response.notification.request.content.userInfo["link"] as? String ?? ""
        await MainActor.run { if let route = Route(link) { Account.shared.route = route } }
    }
}
