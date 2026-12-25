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

enum MainTab: String, CaseIterable {
    case catalog, food, deals, mine, more
    var name: String {
        switch self {
        case .catalog: L("Каталог", "Каталог")
        case .food: L("Питание", "Овқатланиш")
        case .deals: L("Сделки", "Битимлар")
        case .mine: L("Мои", "Менинг")
        case .more: L("Ещё", "Яна")
        }
    }
    var icon: String {
        switch self {
        case .catalog: "text.alignleft"
        case .food: "fork.knife"
        case .deals: "bubble.left"
        case .mine: "folder"
        case .more: "ellipsis"
        }
    }
}
extension EnvironmentValues { @Entry var mainTab: Binding<MainTab> = .constant(.catalog) }

struct TabMenu: View {
    @Environment(\.mainTab) private var tab
    @Environment(Account.self) private var account
    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { t in
                let on = t == tab.wrappedValue
                Button { tab.wrappedValue = t } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.system(size: 18, weight: .medium)).frame(width: 54, height: 28)
                            .foregroundStyle(on ? Color.ink : Color.hint).background(on ? Color.lime : .clear, in: .capsule)
                            .overlay(alignment: .topTrailing) {
                                if t == .deals && account.waiting > 0 {
                                    Text("\(account.waiting)").font(.system(size: 11, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 5)
                                        .frame(minWidth: 18, minHeight: 18).background(Color.danger, in: .capsule).offset(x: -4, y: -4)
                                }
                            }
                        Text(t.name).font(.custom("Onest", fixedSize: 11).weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }.foregroundStyle(on ? Color.primary : Color.hint).frame(maxWidth: .infinity).frame(height: 62).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(t.name)
                .accessibilityValue(t == .deals && account.waiting > 0 ? "\(account.waiting)" : "").accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .background { Color.surface.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Color.line.frame(height: 1) }
    }
}
extension View {
    /// One of the five first pages: its own header instead of the system bar, the menu below.
    func mainPage() -> some View {
        toolbar(.hidden, for: .navigationBar).safeAreaInset(edge: .bottom, spacing: 0) { TabMenu() }.background(Color.page)
    }
}

struct RootView: View {
    @Environment(Account.self) private var account
    @State private var tab = MainTab(rawValue: UserDefaults.standard.string(forKey: "startTab") ?? "") ?? .catalog

    init() {
        // the system bar of the opened pages, in the same letters as the titles
        if let title = UIFont(name: Lang.current == "uz" ? "Onest-Bold" : "Unbounded-Regular_Bold", size: Lang.current == "uz" ? 17 : 14.5) {
            UINavigationBar.appearance().titleTextAttributes = [.font: title]
        }
    }

    var body: some View {
        @Bindable var account = account
        TabView(selection: $tab) {
            CatalogView().toolbar(.hidden, for: .tabBar).tag(MainTab.catalog)
            FoodView().toolbar(.hidden, for: .tabBar).tag(MainTab.food)
            DealsView().toolbar(.hidden, for: .tabBar).tag(MainTab.deals)
            PassesView().toolbar(.hidden, for: .tabBar).tag(MainTab.mine)
            MoreView().toolbar(.hidden, for: .tabBar).tag(MainTab.more)
        }
        .font(.app(.body))
        .sheet(isPresented: $account.askLogin) { LoginView() }
        #if DEBUG
        .task {
            if let r = Route(UserDefaults.standard.string(forKey: "openRoute") ?? "") { account.route = r }
            if UserDefaults.standard.bool(forKey: "openLogin") { account.askLogin = true }
        }
        #endif
        .sheet(isPresented: Binding { account.route != nil } set: { if !$0 { account.route = nil } }) { if let r = account.route { RouteView(route: r).id(r).font(.app(.body)) } }
        .environment(\.mainTab, $tab)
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
