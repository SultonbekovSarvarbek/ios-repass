import SwiftUI
import UIKit

enum Lang {
    static var initial: String { Locale.preferredLanguages.first?.hasPrefix("uz") == true ? "uz" : "ru" }
    static var current: String { UserDefaults.standard.string(forKey: "lang") ?? initial }
}

/// A text in the language chosen in the app: Russian or Uzbek.
func L(_ ru: String, _ uz: String) -> String { Lang.current == "uz" ? uz : ru }

/// Everything that is bought or agreed on happens in the Telegram bot: memberships and meals are services used outside
/// the app (App Review Guideline 3.1.3(e)), so the app takes no money itself.
enum Links {
    static let bot = "https://t.me/repass_uz_bot"
    static func listing(_ id: Int) -> URL { URL(string: "\(bot)?start=l\(id)")! }
    static let food = URL(string: "\(bot)?start=food")!
    static func program(_ code: String) -> URL { URL(string: "\(bot)?start=food_\(code)")! }
    static let support = URL(string: "https://t.me/s_sarvar")!
    static func report(_ id: Int) -> URL {
        var c = URLComponents(string: "https://t.me/s_sarvar")!
        c.queryItems = [URLQueryItem(name: "text", value: L("Жалоба на объявление №\(id): ", "№\(id) эълон устидан шикоят: "))]
        return c.url!
    }
    static var privacy: URL { URL(string: "https://app.repass.uz/privacy?lang=\(Lang.current)")! }
    static var terms: URL { URL(string: "https://app.repass.uz/terms?lang=\(Lang.current)")! }
}

func money(_ n: Int) -> String {
    let digits = String(n)
    var out = ""
    for (i, ch) in digits.enumerated() {
        if i > 0 && (digits.count - i) % 3 == 0 { out.append("\u{00A0}") }
        out.append(ch)
    }
    return out
}
func sum(_ n: Int) -> String { money(n) + "\u{00A0}" + L("сум", "сўм") }

enum Day {
    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tashkent")!
        return c
    }()
    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar; f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func parse(_ s: String?) -> Date? { s.flatMap(iso.date(from:)) }
    static func text(_ d: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendar; f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "ru_RU"); f.dateFormat = Lang.current == "uz" ? "dd.MM.yyyy" : "d MMMM yyyy"
        return f.string(from: d)
    }
    /// Whole days from today to ``date``; 0 when it is today or gone.
    static func left(to date: Date) -> Int {
        max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: date)).day ?? 0)
    }
}

// MARK: - Look: ink, lime and paper, as on repass.uz

extension Color {
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
    static let ink = Color(UIColor(hex: 0x000D1F))
    static let lime = Color(UIColor(hex: 0x4EE40C))
    static let page = pair(0xF2EEE3, 0x000D1F)
    static let surface = pair(0xFCFAF4, 0x0B1B33)
    static let hint = pair(0x5B6472, 0x93A0B4)
    static let line = pair(0xD6D3CB, 0x24344B)
    static let tint = pair(0xCDF5B8, 0x0B2A1C)
    static let accent = pair(0x000D1F, 0x4EE40C)
    static let onAccent = pair(0x4EE40C, 0x000D1F)
}
private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}
extension Font {
    /// Titles and prices: the same font as everything else, only bold.
    static func display(_ style: Font.TextStyle) -> Font { .system(style).weight(.bold) }
}

struct MainButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.vertical, 15).padding(.horizontal, 18)
            .background(Color.accent, in: .capsule).foregroundStyle(Color.onAccent)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
extension View {
    func card(_ padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: .rect(cornerRadius: 20))
    }
}
struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }
}
struct InfoRow: View {
    let name: String, value: String
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) { Text(name).foregroundStyle(Color.hint); Spacer(minLength: 12); Text(value) }
            VStack(alignment: .leading, spacing: 2) { Text(name).foregroundStyle(Color.hint); Text(value) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 11).accessibilityElement(children: .combine)
    }
}
/// The steps of a purchase: numbered, one card.
struct Steps: View {
    let items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, text in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(i + 1)").font(.subheadline.bold()).foregroundStyle(Color.ink)
                        .frame(width: 26, height: 26).background(Color.lime, in: .circle)
                    Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true).padding(.top, 3)
                }.accessibilityElement(children: .combine)
            }
        }.card()
    }
}
struct Remote: View {
    let path: String?
    var body: some View {
        AsyncImage(url: path.flatMap { URL(string: $0, relativeTo: API.base) }) { phase in
            if let image = phase.image { image.resizable().scaledToFill() } else { Color.line.opacity(0.5) }
        }.accessibilityHidden(true)
    }
}
