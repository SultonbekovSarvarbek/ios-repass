import AVFoundation
import SwiftUI

// The blocks the bot's Mini App shows on several pages, in the same words.

/// «Питание» offered where people think of training: the catalog, a listing's page and «Ещё».
struct FoodPromo: View {
    var catalog = false
    @Environment(\.mainTab) private var tab
    @Environment(Account.self) private var account
    var body: some View {
        Button { account.route = nil; tab.wrappedValue = .food } label: {
            Banner(title: catalog ? L("Спортпит — питание по подписке", "Спортпит — обуна асосида овқат") : L("Тренируетесь? Питание на каждый день", "Машғулот қиласизми? Ҳар кунлик овқатланиш"),
                   text: L("Рационы от кухонь-партнёров с доставкой по Ташкенту", "Ҳамкор ошхоналардан рационлар, Тошкент бўйлаб етказиб бериш")) { Remote(path: "/food/cover.jpg") }
        }.buttonStyle(.plain)
    }
}

/// What the membership is: the same rows on its own page, in an offer and in a deal.
struct ListingRows: View {
    let item: Listing
    private var rows: [(String, String)] {
        var r = [(L("Город", "Шаҳар"), Names.city(item.city))]
        if item.isPromo { r.append((L("Что по промокоду", "Промокод нима беради"), item.title)) }
        else if let l = item.left { r.append((L("Осталось", "Қолди"), l.unit == "m" ? L("\(l.n) мес.", "\(l.n) ой") : L("\(l.n) дн.", "\(l.n) кун"))) }
        if let end = item.end { r.append((L("Действует до", "Амал қилади"), Day.text(end))) }
        if let f = item.freezeDays, f > 0 { r.append((L("Заморозка", "Музлатиш"), L("осталось \(f) дн.", "\(f) кун қолди"))) }
        if !item.isPromo, let b = item.bonusDays, b > 0 { r.append((L("Бонусные дни", "Бонус кунлари"), L("+\(b) дн.", "+\(b) кун"))) }
        return r
    }
    var body: some View {
        VStack(spacing: 0) { ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
            if i > 0 { Divider() }
            InfoRow(name: row.0, value: row.1)
        } }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
    }
}
/// The membership an offer or a deal is about, at the end of its page.
struct AboutListing: View {
    let item: Listing
    var body: some View {
        SectionTitle(L("Объявление №\(item.id)", "№\(item.id) эълон"))
        ClubTag(club: item.club, verified: item.verified)
        ListingRows(item: item)
        if let text = item.description, !text.isEmpty { Text(text).fixedSize(horizontal: false, vertical: true).card() }
        Link(destination: Links.support) { Text(L("Написать в поддержку", "Ёрдам хизматига ёзиш")) }.buttonStyle(GhostButton())
    }
}

/// Month by month: what is paid and when.
struct InstallmentNote: View {
    let plan: Listing.Installment
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("Можно в рассрочку", "Бўлиб тўлаш мумкин")).font(.app(.headline))
            Text(L("\(sum(plan.monthly)) в месяц · \(plan.months) мес.", "ойига \(sum(plan.monthly))дан \(plan.months) та тўлов"))
            if let fee = plan.fee, fee > 0, let total = plan.total {
                Text(L("Сразу \(sum(fee)) — комиссия Repass, затем \(plan.months) платежей продавцу. Всего \(sum(total)).", "Дарҳол \(sum(fee)) — Repass комиссияси, кейин сотувчига \(plan.months) та тўлов. Жами \(sum(total))."))
            }
            Text(L("О датах платежей договоритесь с продавцом: Repass график не ведёт.", "Тўлов саналарини сотувчи билан келишинг: Repass жадвал юритмайди.")).foregroundStyle(Color.hint)
        }.font(.app(.subheadline)).fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
    }
}

struct SafetyNote: View {
    var body: some View {
        Label { Text(L("Договариваетесь с продавцом напрямую? Не переводите деньги, пока абонемент не переоформлен на вас в клубе или в приложении 1Fit: в прямой сделке Repass не участвует. Хотите надёжнее — выберите безопасную сделку.", "Сотувчи билан тўғридан-тўғри келишяпсизми? Абонемент клубда ёки 1Fit иловасида сизнинг номингизга ўтказилмагунча пул ўтказманг: тўғридан-тўғри битимда Repass қатнашмайди. Ишончлироқ бўлсин десангиз, хавфсиз битимни танланг.")) }
            icon: { Image(systemName: "checkmark.shield") }
            .font(.app(.footnote)).foregroundStyle(Color.hint).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
    }
}

/// The outlined button under the main one.
struct GhostButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.app(.headline)).multilineTextAlignment(.center).foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).padding(.horizontal, 20)
            .overlay { Capsule().strokeBorder(Color.line, lineWidth: 1.5) }.contentShape(.capsule).opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - The catalog's filters

struct CatalogFilter: Equatable {
    var club = "", city = "", pay = ""
    var count: Int { [club, city, pay].filter { !$0.isEmpty }.count }
    func fits(_ x: Listing) -> Bool {
        (club.isEmpty || x.club == club) && (city.isEmpty || x.city == city) && (pay.isEmpty || (pay == "inst") == (x.installment != nil))
    }
    static func payName(_ code: String) -> String { code == "inst" ? L("В рассрочку", "Бўлиб тўлаш") : L("Полная оплата", "Тўлиқ тўлов") }
}

struct FilterSheet: View {
    let listings: [Listing]
    let apply: (CatalogFilter) -> Void
    @State var draft: CatalogFilter
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    group(L("Клуб", "Клуб"), \.club, [("", L("Все клубы", "Барча клублар"))] + Names.clubOrder.map { ($0, Names.club($0)) }) { code in listings.count { $0.club == code } }
                    group(L("Оплата", "Тўлов"), \.pay, [("", L("Любая оплата", "Ҳар қандай тўлов")), ("inst", CatalogFilter.payName("inst")), ("full", CatalogFilter.payName("full"))]) { code in listings.count { ($0.installment != nil) == (code == "inst") } }
                    group(L("Город", "Шаҳар"), \.city, [("", L("Все города", "Барча шаҳарлар"))] + Names.cityCodes.map { ($0, Names.city($0)) }) { code in listings.count { $0.city == code } }
                }.padding(16)
            }
            .background(Color.page).navigationTitle(L("Фильтры", "Филтрлар")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Закрыть", "Ёпиш")) { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button(L("Сбросить", "Тозалаш")) { apply(CatalogFilter()); dismiss() }.buttonStyle(GhostButton())
                    Button(L("Показать", "Кўрсатиш")) { apply(draft); dismiss() }.buttonStyle(MainButton())
                }.padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
            }
        }
    }
    @ViewBuilder private func group(_ title: String, _ key: WritableKeyPath<CatalogFilter, String>, _ options: [(String, String)], count: @escaping (String) -> Int) -> some View {
        SectionTitle(title)
        VStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                let on = draft[keyPath: key] == option.0, n = option.0.isEmpty ? 0 : count(option.0)
                if i > 0 { Divider().padding(.leading, 16) }
                Button { draft[keyPath: key] = option.0 } label: {
                    HStack(spacing: 10) {
                        Text(option.1); Spacer()
                        if n > 0 { Text("\(n)").font(.app(.footnote)).foregroundStyle(Color.hint) }
                        Image(systemName: on ? "largecircle.fill.circle" : "circle").foregroundStyle(on ? Color.accent : Color.hint)
                    }.padding(.horizontal, 16).padding(.vertical, 13).contentShape(.rect)
                }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.background(Color.surface, in: .rect(cornerRadius: 18))
    }
}

// MARK: - The kitchen's dishes as short silent clips: each plays while it is on the screen, a tap stops it

struct ClipRail: View {
    let clips: [Partner.Clip]
    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 12) { ForEach(clips) { ClipCard(clip: $0) } }
        }.scrollIndicators(.hidden).scrollClipDisabled()
    }
}
private struct ClipCard: View {
    let clip: Partner.Clip
    @State private var playing = true
    @State private var seen = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear.frame(width: 164, height: 292).overlay { Remote(path: clip.poster) }
                .overlay { if seen, let url = URL(string: clip.src, relativeTo: API.base) { ClipPlayer(url: url.absoluteURL, playing: playing) } }
                .overlay { if !playing { Image(systemName: "play.fill").font(.system(size: 20)).foregroundStyle(Color.ink).frame(width: 52, height: 52).background(Color.lime, in: .circle) } }
                .clipShape(.rect(cornerRadius: 18)).contentShape(.rect).onTapGesture { playing.toggle() }
                .accessibilityElement().accessibilityLabel(clip.title).accessibilityAddTraits(.isButton)
            Text(clip.title).font(.app(.footnote)).lineLimit(2).frame(width: 164, alignment: .leading)
        }.onAppear { seen = true }.onDisappear { seen = false }
    }
}
private struct ClipPlayer: UIViewRepresentable {
    let url: URL, playing: Bool
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var looper: AVPlayerLooper?
        var player: AVQueuePlayer?
    }
    func makeUIView(context: Context) -> Surface {
        try? AVAudioSession.sharedInstance().setCategory(.ambient) // the person's music goes on
        let view = Surface(), player = AVQueuePlayer()
        player.isMuted = true; player.preventsDisplaySleepDuringVideoPlayback = false
        view.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url)); view.player = player
        (view.layer as! AVPlayerLayer).player = player; (view.layer as! AVPlayerLayer).videoGravity = .resizeAspectFill
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: Surface, context: Context) { if playing { view.player?.play() } else { view.player?.pause() } }
    static func dismantleUIView(_ view: Surface, coordinator: ()) { view.player?.pause(); view.looper?.disableLooping(); (view.layer as! AVPlayerLayer).player = nil }
}
