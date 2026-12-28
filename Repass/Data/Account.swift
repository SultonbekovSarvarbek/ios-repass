import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import Security
import UIKit
import UserNotifications

struct Me: Decodable, Equatable {
    let id: Int
    let name: String, phone: String, username: String
    let apple: Bool
    let waiting: Int
    let safeFee: Int
    let supportUrl: String
    let sell: SellRules?  // absent: a server from before the form
}
struct SellRules: Decodable, Equatable {
    let fee: Int, shotRequired: Bool, cities: [String], max: Int, descMax: Int
    let commission: Int, installmentFee: Int  // percent of a safe deal; sums when paid month by month
    let instagram: String?  // sellers are asked to follow it
    let autoPrice: Bool  // 1Fit's price is the recommended one, the seller does not name it
    /// The seller names their own price; buyers see it with the commission. Counted as on the server.
    func shown(_ own: Int) -> Int { own + (own * commission + 50) / 100 }
    /// The round sum to type so that buyers see about `shown`.
    func own(of shown: Int) -> Int { commission > 0 ? Swift.max(1000, shown * 100 / (100 + commission) / 1000 * 1000) : shown }
}
struct Uploaded: Decodable {
    struct Read: Decodable { let endDate: String?, freezeDays: Int?, bonusDays: Int? }
    let fileId: String, sig: String, read: Read?
}
struct Advice: Decodable { let recommended: Int, saving: Int, fitTotal: Int? }
/// A listing just sent, or its bill asked for again. `billed`: the bill is in the chat with the bot.
struct Placed: Decodable {
    let id: Int, unpaid: Bool?, billed: Bool?
    static func bill(_ sent: Bool) -> String {
        sent ? L("Счёт за размещение пришёл в чат с ботом Repass в Telegram. После оплаты объявление уйдёт на проверку.", "Жойлаш ҳисоби Telegram’даги Repass боти чатига келди. Тўловдан кейин эълон текширувга кетади.")
            : L("Бот не смог написать вам в Telegram. Откройте @repass_uz_bot, нажмите «Старт», а потом запросите счёт ещё раз в «Моих объявлениях».", "Бот сизга Telegram’да ёза олмади. @repass_uz_bot ни очиб, «Старт» босинг, кейин «Эълонларим» бўлимида ҳисобни қайта сўранг.")
    }
}
struct Contact: Decodable, Hashable { let name: String?; let phone: String?; let username: String? }

struct Offer: Decodable, Identifiable, Hashable {
    struct Can: Decodable, Hashable { let answer: Bool, withdraw: Bool, again: Bool }
    let id: Int
    let side: String, status: String, state: String
    let price: Int, asking: Int
    let listing: Listing
    let waiting: Bool
    let can: Can
    let seller: Contact?
    let buyer: Contact?
    /// Once agreed: what a safe deal costs at this price.
    struct Fees: Decodable, Hashable {
        struct Safe: Decodable, Hashable { let fee: Int?, total: Int?, net: Int? }
        let safe: Safe?
    }
    let fees: Fees?
}
struct Deal: Decodable, Identifiable, Hashable {
    struct Can: Decodable, Hashable { let answer: Bool, quit: Bool }
    let id: Int
    let side: String, status: String, state: String
    let price: Int, fee: Int, total: Int
    let net: Int?
    let listing: Listing
    let waiting: Bool
    let can: Can
}
struct Alert: Decodable, Identifiable, Hashable { let id: Int; let club: String; let city: String; let maxPrice: Int? }

/// A listing with what only a signed-in person sees: the text, the seller, one's own offer and deal.
struct ListingDetails: Decodable {
    struct Extra: Decodable { let description: String?; let seller: Contact? }
    let extra: Extra
    let own: Bool
    let offer: Offer?
    let deal: Deal?
    let dealPrice: Int?
    enum CodingKeys: String, CodingKey { case extra = "listing", own, offer, deal, dealPrice }
}
struct OwnListing: Decodable, Identifiable, Hashable {
    let id: Int, price: Int
    let club: String, city: String, endDate: String, status: String
    let rejectReason: String?
    let canSold: Bool, canWithdraw: Bool
    struct Left: Codable, Hashable { var n: Int; var unit: String }  // "m" months, "d" days
    let left: Left
    let freezeDays: Int?
    let description: String?
    let kind: String
    let canEdit: Bool
    let live: Bool?, canPay: Bool?
    let priceAuto: Bool?  // absent: a server from before the short edit
    var canChange: Bool { canEdit && kind != "promo" && priceAuto != nil }
}

struct Failure: LocalizedError {
    let status: Int, code: String, message: String
    var errorDescription: String? { message }
    static var network: Failure { Failure(status: 0, code: "network", message: L("Нет связи. Проверьте интернет и попробуйте ещё раз.", "Алоқа йўқ. Интернетни текшириб, қайта уриниб кўринг.")) }
}

/// The session token: in the Keychain, on this phone only.
private enum Vault {
    static let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "uz.repass.app", kSecAttrAccount: "session"]
    static func read() -> String? {
        var out: CFTypeRef?
        let q = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func write(_ token: String?) {
        SecItemDelete(query as CFDictionary)
        guard let token else { return }
        let q = query.merging([kSecValueData: Data(token.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 }
        SecItemAdd(q as CFDictionary, nil)
    }
}

/// Where a push or a link leads.
enum Route: Hashable {
    case offer(Int), deal(Int), listing(Int), my
    init?(_ link: String) {
        let parts = link.split(separator: ":")
        let id = parts.count == 2 ? Int(parts[1]) : nil
        switch (parts.first, id) {
        case ("offer", let id?): self = .offer(id)
        case ("deal", let id?): self = .deal(id)
        case ("listing", let id?): self = .listing(id)
        case ("my", _): self = .my
        default: return nil
        }
    }
}

/// The signed-in person: the same account as in the bot (Telegram), or one made with Apple.
@MainActor @Observable
final class Account {
    static let shared = Account()

    private(set) var me: Me?
    private(set) var offers: [Offer] = []
    private(set) var deals: [Deal] = []
    private(set) var waiting = 0
    private(set) var loaded = false
    private(set) var failed = false
    private(set) var alerts: [Alert] = []
    private(set) var mine: [OwnListing] = []
    private(set) var pushDenied = false
    var askLogin = false
    var route: Route?
    /// The code that came with the bot's button.
    var linkCode: String?

    private var token: String?
    private var device: String?
    private var login: Login?
    private struct Login: Codable { let id: String, secret: String, url: String }

    var signedIn: Bool { token != nil }

    init() {
        // After the app is deleted and installed again the Keychain still holds the old session: start anew.
        if !UserDefaults.standard.bool(forKey: "installed") { Vault.write(nil); UserDefaults.standard.set(true, forKey: "installed") }
        token = Vault.read()
        login = UserDefaults.standard.data(forKey: "login").flatMap { try? JSONDecoder().decode(Login.self, from: $0) }
        #if DEBUG
        if let t = ProcessInfo.processInfo.environment["REPASS_TOKEN"] { token = t }
        #endif
    }

    // MARK: requests

    func call<T: Decodable>(_ method: String, _ path: String, _ body: [String: Any]? = nil, form: (data: Data, type: String)? = nil) async throws -> T {
        var request = URLRequest(url: API.base.appending(path: path))
        request.httpMethod = method
        request.timeoutInterval = form == nil ? 20 : 90 // a picture goes up and is read there
        request.setValue(Lang.current, forHTTPHeaderField: "Accept-Language")
        let used = token
        if let used { request.setValue("app \(used)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let form { request.httpBody = form.data; request.setValue(form.type, forHTTPHeaderField: "Content-Type") }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { if API.cancelled(error) { throw CancellationError() }; throw Failure.network }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let problem = try? JSONDecoder().decode(Problem.self, from: data)
            if status == 401, path.hasPrefix("api/"), used != nil, used == token { forget() } // signed out elsewhere, or the account is gone
            throw Failure(status: status, code: problem?.error ?? "", message: problem?.message ?? L("Не получилось. Попробуйте ещё раз.", "Бўлмади. Қайта уриниб кўринг."))
        }
        do { return try API.decoder.decode(T.self, from: data) }
        catch { throw Failure(status: status, code: "format", message: L("Не получилось. Обновите приложение.", "Бўлмади. Иловани янгиланг.")) }
    }
    private struct Done: Decodable {}
    private struct Problem: Decodable { let error: String?; let message: String? }

    // MARK: signing in

    private struct Session: Decodable { let token: String }

    /// Opens the bot; the code it gives is typed in the app or comes back with its button.
    func startTelegram() async throws -> URL {
        let new: Login = try await call("POST", "auth/app/start", [:])
        login = new
        UserDefaults.standard.set(try? JSONEncoder().encode(new), forKey: "login") // the app may be closed meanwhile
        guard let url = URL(string: new.url) else { throw Failure.network }
        return url
    }
    func finishTelegram(code: String) async throws {
        guard let login else { throw Failure(status: 0, code: "no_login", message: L("Сначала нажмите «Войти через Telegram».", "Аввал «Telegram орқали кириш» тугмасини босинг.")) }
        let session: Session = try await call("POST", "auth/app/finish", ["id": login.id, "secret": login.secret, "code": code])
        await enter(session.token)
    }
    func apple(_ credential: ASAuthorizationAppleIDCredential, nonce: String) async throws {
        guard let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else { throw Failure.network }
        var body: [String: Any] = ["token": token, "nonce": nonce]
        if let code = credential.authorizationCode.flatMap({ String(data: $0, encoding: .utf8) }) { body["code"] = code }
        if let name = credential.fullName { body["name"] = PersonNameComponentsFormatter().string(from: name) }
        let session: Session = try await call("POST", "auth/app/apple", body)
        await enter(session.token)
    }
    static func nonce() -> String { SymmetricKey(size: .bits256).withUnsafeBytes { Data($0).map { String(format: "%02x", $0) }.joined() } }
    static func sha256(_ text: String) -> String { SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined() }

    private func enter(_ new: String) async {
        token = new
        Vault.write(new)
        login = nil
        linkCode = nil
        UserDefaults.standard.removeObject(forKey: "login")
        await refresh()
        await askPushes()
    }
    private func forget() {
        token = nil
        Vault.write(nil)
        me = nil; offers = []; deals = []; alerts = []; mine = []; waiting = 0; loaded = false; failed = false
        setBadge()
    }
    func signOut() async {
        let _: Done? = try? await call("POST", "api/app/logout", [:])
        forget()
    }
    func deleteAccount() async throws {
        let _: Done = try await call("POST", "api/app/delete", [:])
        forget()
    }

    // MARK: data

    private struct Offers: Decodable { let items: [Offer]; let deals: [Deal]; let waiting: Int }
    func refresh() async {
        guard signedIn else { return }
        do {
            async let person: Me = call("GET", "api/app/me")
            async let all: Offers = call("GET", "api/offers")
            let (p, a) = try await (person, all)
            guard signedIn else { return }
            me = p; offers = a.items; deals = a.deals; waiting = a.waiting; failed = false
        } catch is CancellationError { return } catch { failed = true }
        loaded = true
        setBadge()
    }
    func saveProfile(name: String, phone: String) async throws {
        me = try await call("POST", "api/app/profile", ["name": name, "phone": phone])
    }
    func details(_ id: Int) async throws -> ListingDetails { try await call("GET", "api/listings/\(id)") }
    /// The operator sees which listings people call about; never in the way of the call itself.
    func tapped(_ action: String, listing: Int) {
        Task { let _: Done? = try? await call("POST", "api/listings/\(listing)/contact", ["action": action]) }
    }

    private struct OneOffer: Decodable { let offer: Offer; let waiting: Int }
    private struct OneDeal: Decodable { let deal: Deal; let waiting: Int }
    private func took(_ r: OneOffer) -> Offer {
        offers.removeAll { $0.id == r.offer.id }
        offers.insert(r.offer, at: 0)
        waiting = r.waiting
        setBadge()
        return r.offer
    }
    private func took(_ r: OneDeal) -> Deal {
        deals.removeAll { $0.id == r.deal.id }
        deals.insert(r.deal, at: 0)
        waiting = r.waiting
        setBadge()
        return r.deal
    }
    func offer(_ id: Int) async throws -> Offer { took(try await call("GET", "api/offers/\(id)") as OneOffer) }
    func deal(_ id: Int) async throws -> Deal { took(try await call("GET", "api/deals/\(id)") as OneDeal) }
    func bid(listing: Int, price: Int) async throws -> Offer { took(try await call("POST", "api/listings/\(listing)/offer", ["price": price]) as OneOffer) }
    func answer(offer: Int, _ action: String, price: Int? = nil) async throws -> Offer {
        took(try await call("POST", "api/offers/\(offer)/\(action)", price.map { ["price": $0] } ?? [:]) as OneOffer)
    }
    func safeDeal(listing: Int) async throws -> Deal { took(try await call("POST", "api/listings/\(listing)/deal", [:]) as OneDeal) }
    func answer(deal: Int, _ action: String) async throws -> Deal { took(try await call("POST", "api/deals/\(deal)/\(action)", [:]) as OneDeal) }

    private struct Alerts: Decodable { let items: [Alert] }
    func loadAlerts() async throws { alerts = (try await call("GET", "api/alerts") as Alerts).items }
    func addAlert(club: String, city: String, maxPrice: Int?) async throws {
        var body: [String: Any] = ["club": club, "city": city]
        if let maxPrice { body["max_price"] = maxPrice }
        alerts = (try await call("POST", "api/alerts", body) as Alerts).items
        await askPushes()
    }
    func removeAlert(_ id: Int) async throws { alerts = (try await call("DELETE", "api/alerts/\(id)") as Alerts).items }

    private struct Mine: Decodable { let items: [OwnListing] }
    func loadMine() async throws { mine = (try await call("GET", "api/my") as Mine).items }
    func own(_ id: Int, _ action: String) async throws {
        let _: Done = try await call("POST", "api/listings/\(id)/\(action)", [:])
        try await loadMine()
    }

    /// The time left, the freeze days and the text; the listing is checked again before it is back in the catalog.
    func change(_ id: Int, left: OwnListing.Left, freeze: Int, description: String) async throws {
        let _: Done = try await call("POST", "api/listings/\(id)/terms",
                                     ["left": ["n": left.n, "unit": left.unit], "freeze_days": freeze, "description": description])
        try? await loadMine()
    }

    // MARK: selling

    func upload(screenshot jpeg: Data) async throws -> Uploaded {
        let edge = "repass-\(UUID().uuidString)"
        var body = Data("--\(edge)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"screenshot.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        body.append(jpeg)
        body.append(Data("\r\n--\(edge)--\r\n".utf8))
        return try await call("POST", "api/screenshot", form: (body, "multipart/form-data; boundary=\(edge)"))
    }
    private struct Advised: Decodable { let advice: Advice? }
    func advice(end: Date, bonus: Int) async throws -> Advice? {
        (try await call("POST", "api/advice", ["club": "1fit", "end_date": Day.code(end), "bonus_days": bonus]) as Advised).advice
    }
    func place(_ draft: [String: Any]) async throws -> Placed {
        let placed: Placed = try await call("POST", "api/listings", draft)
        try? await loadMine()
        return placed
    }
    func billAgain(_ id: Int) async throws -> Placed { try await call("POST", "api/listings/\(id)/invoice", [:]) }

    // MARK: pushes

    func askPushes() async {
        pushDenied = !((try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false)
        if !pushDenied { UIApplication.shared.registerForRemoteNotifications() }
    }
    /// Every start: the token may have changed, or the permission may have been given in Settings.
    func renewPushes() async {
        guard signedIn else { return }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        pushDenied = status == .denied
        if status == .authorized || status == .provisional { UIApplication.shared.registerForRemoteNotifications() }
    }
    func gotDevice(_ hex: String) async { device = hex; await sendDevice() }
    func sendDevice() async {
        guard signedIn, let device else { return }
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        let _: Done? = try? await call("POST", "api/app/device", ["device": device, "sandbox": sandbox])
    }
    private func setBadge() { UNUserNotificationCenter.current().setBadgeCount(waiting) { _ in } }

    /// repass://login?code=123456 — the bot's button.
    func open(_ url: URL) {
        guard url.scheme == "repass", url.host() == "login", !signedIn else { return }
        linkCode = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "code" }?.value
        askLogin = true
    }
}
