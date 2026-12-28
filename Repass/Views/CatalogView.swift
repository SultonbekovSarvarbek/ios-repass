import SwiftUI

struct CatalogView: View {
    enum Sort: Hashable { case fresh, cheap, long }
    @Environment(Store.self) private var store
    @Environment(\.mainTab) private var tab
    @State private var path = NavigationPath()
    @State private var filter = CatalogFilter()
    @State private var showFilters = false
    @Environment(\.openURL) private var openURL
    @State private var sort = Sort.fresh
    @State private var onlyFavourites = false
    @State private var showAlerts = false

    private var shown: [Listing] {
        let rows = store.listings.filter {
            !store.hidden.contains($0.id) && filter.fits($0)
                && (!onlyFavourites || store.favourites.contains($0.id))
        }
        switch sort {
        case .fresh: return rows
        case .cheap: return rows.filter { !$0.sold }.sorted { $0.price < $1.price }
        case .long: return rows.filter { !$0.sold }.sorted { $0.endDate > $1.endDate }
        }
    }
    private var vip: [Listing] { sort == .fresh ? shown.filter { $0.vip == true && !$0.sold } : [] }
    private var sales: [FoodSale] { onlyFavourites ? [] : Array((store.kitchens?.sales ?? []).prefix(3)) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    BrandBar {
                        RoundButton(icon: "bell", name: L("Уведомить о новых", "Янгиларидан хабар бериш")) { showAlerts = true }
                        RoundButton(icon: onlyFavourites ? "heart.fill" : "heart", name: L("Избранное", "Сараланганлар")) { onlyFavourites.toggle() }
                    }
                    HStack(alignment: .center) { PageTitle(L("Абонементы", "Абонементлар")); LangSwitch() }
                    filters
                    if !onlyFavourites {
                        FoodPromo(catalog: true)
                        NavigationLink { SafeDealView() } label: {
                            Banner(title: L("Безопасная сделка", "Хавфсиз битим"), text: L("Абонемент оформят на вас, или мы вернём деньги", "Абонемент номингизга ўтказилади ёки пулни қайтарамиз")) { Image(systemName: "checkmark.shield").font(.system(size: 24, weight: .medium)) }
                        }.buttonStyle(.plain)
                    }
                    if !store.loaded { ProgressView().padding(.top, 80) }
                    else if store.failed && store.listings.isEmpty { Offline { await store.loadCatalog() } }
                    else if shown.isEmpty {
                        ContentUnavailableView(onlyFavourites ? L("В избранном пока пусто", "Сараланганлар ҳозирча бўш") : L("Ничего не нашлось", "Ҳеч нарса топилмади"),
                                               systemImage: onlyFavourites ? "heart" : "magnifyingglass",
                                               description: Text(onlyFavourites ? L("Нажмите на сердечко в объявлении", "Эълондаги юракчани босинг") : L("Измените фильтры", "Филтрларни ўзгартиринг")))
                    }
                    if !vip.isEmpty {
                        SectionTitle(L("VIP-объявления", "VIP-эълонлар"))
                        ForEach(vip) { row($0) }
                    }
                    if !sales.isEmpty {
                        SectionTitle(L("Продают остаток питания", "Қолган кунлар сотувда"))
                        ForEach(sales) { FoodSaleRow(sale: $0) }
                    }
                    if !(vip.isEmpty && sales.isEmpty) { SectionTitle(L("Абонементы", "Абонементлар")) }
                    ForEach(shown.filter { x in !vip.contains { $0.id == x.id } }) { row($0) }
                    if store.loaded && !onlyFavourites {
                        Button { showAlerts = true } label: { Label(L("Сообщить о новых", "Янгиларидан хабар бериш"), systemImage: "bell") }.buttonStyle(GhostButton())
                    }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationDestination(for: Listing.self) { ListingView(item: $0) }
            .navigationDestination(isPresented: $showAlerts) { AlertsView() }
            .mainPage()
            .sheet(isPresented: $showFilters) { FilterSheet(listings: store.listings.filter { !$0.sold }, apply: { filter = $0 }, draft: filter).font(.app(.body)) }
            .refreshable { await store.loadCatalog() }
            .task {
                if !store.loaded { await store.loadCatalog() }
                if !store.foodLoaded { await store.loadFood() } // the remaining days on sale
                #if DEBUG
                let id = UserDefaults.standard.integer(forKey: "openListing")
                if UserDefaults.standard.bool(forKey: "openFilters") { showFilters = true }
                if id > 0, path.isEmpty, let x = id == 1 ? store.listings.first : store.listings.first(where: { $0.id == id }) { path.append(x) }
                #endif
            }
        }
    }

    private func row(_ item: Listing) -> some View { NavigationLink(value: item) { Ticket(item: item) }.buttonStyle(.plain) }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Button { showFilters = true } label: { Chip(text: L("Фильтры", "Филтрлар"), icon: "slider.horizontal.3", count: filter.count) }.buttonStyle(.plain)
                Menu {
                    Picker("", selection: $sort) {
                        Text(L("Сначала новые", "Аввал янгилари")).tag(Sort.fresh)
                        Text(L("Сначала дешевле", "Аввал арзонлари")).tag(Sort.cheap)
                        Text(L("Дольше срок", "Муддати узунроқ")).tag(Sort.long)
                    }
                } label: { Chip(text: [.fresh: L("Новые", "Янги"), .cheap: L("Дешевле", "Арзон"), .long: L("Дольше", "Узоқ")][sort]!, icon: "arrow.up.arrow.down", on: sort != .fresh) }
                if !filter.club.isEmpty { chosen(Names.club(filter.club), \.club) }
                if !filter.city.isEmpty { chosen(Names.city(filter.city), \.city) }
                if !filter.pay.isEmpty { chosen(CatalogFilter.payName(filter.pay), \.pay) }
                Button { openURL(Links.group) } label: { Chip(text: L("Группа Repass", "Repass гуруҳи"), icon: "person.2") }.buttonStyle(.plain)
            }
        }.scrollIndicators(.hidden).scrollClipDisabled()
    }
    private func chosen(_ name: String, _ key: WritableKeyPath<CatalogFilter, String>) -> some View {
        Button { filter[keyPath: key] = "" } label: { Chip(text: name, tail: "xmark", on: true) }.buttonStyle(.plain).accessibilityHint(L("Убрать фильтр", "Филтрни олиб ташлаш"))
    }
}

struct Chip: View {
    let text: String
    var icon: String?, tail: String?
    var count = 0
    var on = false
    var body: some View {
        HStack(spacing: 7) {
            if let icon { Image(systemName: icon).font(.system(size: 14, weight: .medium)) }
            Text(text)
            if count > 0 { Text("\(count)").font(.app(.caption).weight(.semibold)).foregroundStyle(Color.onAccent).frame(minWidth: 20, minHeight: 20).background(Color.accent, in: .circle) }
            if let tail { Image(systemName: tail).font(.system(size: 11, weight: .semibold)) }
        }
        .font(.app(.subheadline).weight(.semibold)).padding(.horizontal, 14).frame(minHeight: 40)
        .foregroundStyle(on ? Color.onAccent : Color.primary)
        .background(on ? Color.accent : Color.surface, in: .capsule).overlay { Capsule().strokeBorder(on ? .clear : Color.line, lineWidth: 1.5) }.contentShape(.capsule)
    }
}

/// RU / UZ beside the title.
struct LangSwitch: View {
    @AppStorage("lang") private var lang = Lang.initial
    var body: some View {
        HStack(spacing: 2) {
            ForEach(["ru", "uz"], id: \.self) { code in
                Button { lang = code } label: {
                    Text(code.uppercased()).font(.app(.footnote).weight(.medium)).padding(.horizontal, 12).padding(.vertical, 8)
                        .foregroundStyle(lang == code ? Color.onAccent : Color.primary).background(lang == code ? Color.accent : .clear, in: .capsule).contentShape(.capsule)
                }.buttonStyle(.plain).accessibilityLabel(code == "ru" ? "Русский" : "Ўзбекча").accessibilityAddTraits(lang == code ? .isSelected : [])
            }
        }.padding(3).background(Color.surface, in: .capsule).fixedSize()
    }
}

struct Offline: View {
    let retry: () async -> Void
    var body: some View {
        ContentUnavailableView {
            Label(L("Нет связи", "Алоқа йўқ"), systemImage: "wifi.slash")
        } description: { Text(L("Проверьте интернет и попробуйте ещё раз", "Интернетни текшириб, қайта уриниб кўринг")) }
        actions: { Button(L("Повторить", "Қайта уриниш")) { Task { await retry() } }.buttonStyle(.bordered) }
    }
}

struct ClubTag: View {
    let club: String
    var verified = false
    var lines = 1
    var body: some View {
        HStack(spacing: 7) {
            Group {
                if club == "1fit" { Image("club-1fit").resizable().scaledToFit().padding(.horizontal, 1).frame(width: 24, height: 24).background(Color(red: 0.2, green: 0.28, blue: 0.96)) }
                else if Names.clubs[club] != nil { Image("club-\(club)").resizable().scaledToFill() }
                else { Color.line }
            }.frame(width: 24, height: 24).clipShape(.circle).accessibilityHidden(true)
            Text(Names.club(club)).font(.app(.subheadline).weight(.semibold)).lineLimit(lines)
            if verified {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .black)).foregroundStyle(Color.ink).frame(width: 15, height: 15).background(Color.lime, in: .circle)
                    Text(L("Проверено", "Текширилган")).font(.app(.caption).weight(.semibold)).lineLimit(1)
                }.fixedSize()
            }
        }
    }
}

/// A ticket: what it is on the left, the price on the tear-off stub.
struct TicketShape<Main: View>: View {
    let price: Int
    var note: String?
    @ViewBuilder let main: Main
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) { main }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text(money(price)).font(.display(.callout)).tracking(-0.15).lineLimit(1).minimumScaleFactor(0.7)
                Text(L("сум", "сўм")).font(.app(.caption)).foregroundStyle(Color.hint)
                if let note { Text(note).font(.app(.caption).weight(.semibold)) }
            }
            .padding(.horizontal, 14).frame(width: 132, alignment: .trailing).frame(maxHeight: .infinity)
            .overlay(alignment: .leading) {
                Line().stroke(Color.line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(width: 1).padding(.vertical, 12)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.surface)
        .overlay(alignment: .topTrailing) { notch.offset(x: -125, y: -7) }
        .overlay(alignment: .bottomTrailing) { notch.offset(x: -125, y: 7) }
        .clipShape(.rect(cornerRadius: 18)).contentShape(.rect)
    }
    private var notch: some View { Circle().fill(Color.page).frame(width: 14, height: 14) }
    private struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { $0.move(to: .init(x: r.midX, y: r.minY)); $0.addLine(to: .init(x: r.midX, y: r.maxY)) } }
    }
}

struct Ticket: View {
    let item: Listing
    var body: some View {
        TicketShape(price: item.price, note: item.feeOnTop != true && item.priceNegotiable && !item.sold ? L("договорная", "келишилади") : nil) {
            ClubTag(club: item.club, verified: item.verified)
            Text(item.title).font(.app(.headline))
            Text([Names.city(item.city), item.end.map { L("до \(Day.text($0))", "\(Day.text($0)) гача") }].compactMap { $0 }.joined(separator: " · "))
                .font(.app(.footnote)).foregroundStyle(Color.hint)
            if item.sold { Badge(text: L("Продано", "Сотилди"), lime: false) }
            else {
                if item.vip == true || item.top == true || item.isPromo {
                    HStack(spacing: 6) {
                        if item.vip == true { Badge(text: "VIP", lime: true) }
                        if item.top == true { Badge(text: L("ТОП", "ТОП"), lime: true) }
                        if item.isPromo { Badge(text: L("Промокод", "Промокод"), lime: false) }
                    }
                }
                if item.installment != nil, let p = item.payment { Badge(text: p, lime: false) }
            }
            if !item.sold, let saving = item.monthCost?.saving { Badge(text: L("Выгода \(saving)%", "\(saving)% фойда"), lime: true) }
        }
        .overlay { if item.vip == true && !item.sold { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.lime, lineWidth: 2) } }
        .opacity(item.sold ? 0.6 : 1).accessibilityElement(children: .combine)
    }
}

struct Badge: View {
    let text: String, lime: Bool
    var body: some View {
        Text(text).font(.app(.caption).weight(.medium)).padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundStyle(lime ? Color.ink : Color.primary).background(lime ? Color.lime : Color.page, in: .capsule)
    }
}
