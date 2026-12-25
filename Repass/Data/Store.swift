import Foundation
import Observation
import UserNotifications

enum API {
    static let base: URL = {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["REPASS_API"], let url = URL(string: s) { return url }
        #endif
        return URL(string: "https://app.repass.uz/")!
    }()
    static func get<T: Decodable>(_ path: String) async throws -> T {
        var request = URLRequest(url: base.appending(path: path))
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try decoder.decode(T.self, from: data)
    }
    static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }
    static func cancelled(_ error: Error) -> Bool { error is CancellationError || (error as? URLError)?.code == .cancelled }
}

/// What the server shows to anyone, and this phone's own marks: favourites and hidden listings.
@MainActor @Observable
final class Store {
    private(set) var listings: [Listing] = []
    private(set) var loaded = false
    private(set) var failed = false
    private(set) var programs: [Program] = []
    private(set) var kitchens: Kitchens?
    private(set) var foodLoaded = false
    private(set) var foodFailed = false
    private(set) var favourites = Set(UserDefaults.standard.array(forKey: "favourites") as? [Int] ?? [])
    private(set) var hidden = Set(UserDefaults.standard.array(forKey: "hidden") as? [Int] ?? [])

    func loadCatalog() async {
        do {
            let data: Catalog = try await API.get("public/catalog")
            listings = data.items; failed = false; loaded = true
        } catch {
            if API.cancelled(error) { return }
            failed = true; loaded = true
        }
    }
    func loadFood() async {
        async let kitchens: Kitchens = API.get("public/partners")
        async let own: Nutrition = API.get("public/nutrition")
        do {
            let (k, n) = try await (kitchens, own)
            self.kitchens = k; programs = k.sportfit ? n.programs : []; foodFailed = false; foodLoaded = true
        } catch {
            if API.cancelled(error) { return }
            foodFailed = true; foodLoaded = true
        }
    }
    func toggleFavourite(_ id: Int) {
        favourites.formSymmetricDifference([id])
        UserDefaults.standard.set(Array(favourites), forKey: "favourites")
    }
    func hide(_ id: Int) { hidden.insert(id); UserDefaults.standard.set(Array(hidden), forKey: "hidden") }
    func showHidden() { hidden = []; UserDefaults.standard.removeObject(forKey: "hidden") }
}

/// The person's own membership, kept on this phone only: how much is left and a reminder before it ends.
struct Pass: Codable, Identifiable, Hashable {
    var id = UUID()
    var club = "1fit"
    var start = Date.now
    var end = Day.calendar.date(byAdding: .year, value: 1, to: .now)!
    var remind = true

    var daysLeft: Int { Day.left(to: end) }
    var used: Double {
        let whole = end.timeIntervalSince(start)
        return whole > 0 ? min(1, max(0, Date.now.timeIntervalSince(start) / whole)) : 1
    }
}

@MainActor @Observable
final class Passes {
    private(set) var items: [Pass]
    static let remindBefore = [30, 7, 1]

    init() {
        items = UserDefaults.standard.data(forKey: "passes").flatMap { try? JSONDecoder().decode([Pass].self, from: $0) } ?? []
    }
    /// False when reminders are asked for but the phone does not allow them.
    func save(_ pass: Pass) async -> Bool {
        if let i = items.firstIndex(where: { $0.id == pass.id }) { items[i] = pass } else { items.append(pass) }
        store()
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids(pass))
        guard pass.remind else { return true }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        for (days, id) in zip(Self.remindBefore, ids(pass)) {
            guard let day = Day.calendar.date(byAdding: .day, value: -days, to: pass.end) else { continue }
            var at = Day.calendar.dateComponents([.year, .month, .day], from: day)
            at.hour = 10; at.timeZone = Day.calendar.timeZone
            guard let when = Day.calendar.date(from: at), when > .now else { continue }
            let content = UNMutableNotificationContent()
            content.title = Names.club(pass.club)
            content.body = L("Абонемент закончится через \(days) дн.", "Абонемент \(days) кундан кейин тугайди")
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: false)))
        }
        return true
    }
    func delete(_ pass: Pass) {
        items.removeAll { $0.id == pass.id }
        store()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids(pass))
    }
    private func ids(_ pass: Pass) -> [String] { Self.remindBefore.map { "\(pass.id)-\($0)" } }
    private func store() { UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: "passes") }
}
