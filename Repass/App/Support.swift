import SwiftUI
import UIKit

enum Lang {
    static var initial: String { Locale.preferredLanguages.first?.hasPrefix("uz") == true ? "uz" : "ru" }
    static var current: String { UserDefaults.standard.string(forKey: "lang") ?? initial }
}

/// A text in the language chosen in the app: Russian or Uzbek.
func L(_ ru: String, _ uz: String) -> String { Lang.current == "uz" ? uz : ru }

/// Everything that is paid for is paid outside the app, and the bill for placing a listing comes from the Telegram bot: memberships and meals are services used outside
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
    static let group = URL(string: "https://t.me/repass_group")!
    static var offer: URL { URL(string: "https://app.repass.uz/offer?lang=\(Lang.current)")! }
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
    static func code(_ d: Date) -> String { iso.string(from: d) }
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
    static let danger = pair(0xC2362B, 0xFF7466)
    static let badTint = pair(0xF6DCD3, 0x2E1F2B)
    static let accent = pair(0x000D1F, 0x4EE40C)
    static let onAccent = pair(0x4EE40C, 0x000D1F)
}
private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}
extension Font {
    /// Titles and prices, as in the bot's Mini App: Unbounded.
    /// It has no Uzbek Қ, Ғ, Ҳ: a text with one of them is set in bold Onest whole, not letter by letter.
    static func display(_ style: Font.TextStyle, for text: String = "") -> Font {
        let size: CGFloat = switch style { case .largeTitle: 34; case .title: 28; case .title2: 22; case .title3: 17; default: 14.5 }
        return .custom(lacks(text) ? "Onest" : "Unbounded", size: size, relativeTo: style).weight(.bold)
    }
    static func lacks(_ text: String) -> Bool { text.contains { "ҚқҒғҲҳ".contains($0) } }
    /// Everything else: Onest, in the Mini App's sizes.
    static func app(_ style: Font.TextStyle) -> Font {
        let size: CGFloat = switch style { case .subheadline: 14.5; case .footnote: 13.5; case .caption: 12; case .caption2: 11; default: 16 }
        return .custom("Onest", size: size, relativeTo: style).weight(style == .headline ? .semibold : .regular)
    }
}

struct MainButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.app(.headline)).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).padding(.horizontal, 20)
            .background(Color.accent, in: .capsule).foregroundStyle(Color.onAccent)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
extension View {
    func card(_ padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: .rect(cornerRadius: 18))
    }
}
struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(.app(.caption).weight(.semibold)).tracking(1).foregroundStyle(Color.hint)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12).padding(.horizontal, 4).padding(.bottom, -4)
            .accessibilityLabel(text)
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
/// The steps of a purchase: numbered, one card, a line between them.
struct Steps: View {
    let items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, text in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(i + 1).").font(.app(.body).weight(.bold)).monospacedDigit().frame(width: 22, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 0) {
                        if i > 0 { Color.line.frame(height: 1) }
                        Text(text).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10)
                    }
                }.accessibilityElement(children: .combine)
            }
        }.padding(.horizontal, 14).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).background(Color.surface, in: .rect(cornerRadius: 18))
    }
}
/// The logo and the name over each of the five pages, as in the Mini App; round buttons on the right.
struct BrandBar<Buttons: View>: View {
    @ViewBuilder var buttons: Buttons
    var body: some View {
        HStack(spacing: 11) {
            Image("Mark").resizable().scaledToFit().padding(6).frame(width: 40, height: 40).background(.white, in: .rect(cornerRadius: 9)).accessibilityHidden(true)
            Text("Repass").font(.display(.title3)).tracking(-0.3)
            Spacer()
            buttons
        }.padding(.top, 8).padding(.bottom, 6)
    }
}
struct RoundButton: View {
    let icon: String, name: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .medium)).frame(width: 42, height: 42)
                .background(Color.surface, in: .circle).overlay { Circle().strokeBorder(Color.line, lineWidth: 1) }.contentShape(.circle)
        }.buttonStyle(.plain).accessibilityLabel(name)
    }
}
struct PageTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.display(.title2, for: text)).tracking(-0.45).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
    }
}
/// The sum on the lime card: a big number, the currency small beside it.
struct BigSum: View {
    let value: Int
    var body: some View {
        (Text(money(value)).font(.display(.title)).tracking(-0.8) + Text(" " + L("сум", "сўм")).font(.app(.subheadline).weight(.medium)).foregroundStyle(Color.ink.opacity(0.66)))
            .minimumScaleFactor(0.6).lineLimit(1)
    }
}
/// A way to another part of the app: an outlined card with a picture or an icon.
struct Banner<Picture: View>: View {
    let title: String, text: String
    @ViewBuilder let picture: Picture
    var body: some View {
        HStack(spacing: 12) {
            picture.frame(width: 56, height: 56).background(Color.tint).clipShape(.rect(cornerRadius: 14)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.app(.headline))
                Text(text).font(.app(.footnote)).foregroundStyle(Color.hint)
            }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.hint).accessibilityHidden(true)
        }
        .padding(16).background(Color.surface, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.accent, lineWidth: 1.5) }.contentShape(.rect)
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
