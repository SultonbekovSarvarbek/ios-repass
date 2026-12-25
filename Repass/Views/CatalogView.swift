import SwiftUI

struct CatalogView: View {
    enum Sort: Hashable { case fresh, cheap, long }
    @Environment(Store.self) private var store
    @State private var path: [Listing] = []
    @State private var club = ""
    @State private var city = ""
    @State private var sort = Sort.fresh
    @State private var onlyFavourites = false
    @State private var showAlerts = false

    private var shown: [Listing] {
        let rows = store.listings.filter {
            !store.hidden.contains($0.id) && (club.isEmpty || $0.club == club) && (city.isEmpty || $0.city == city)
                && (!onlyFavourites || store.favourites.contains($0.id))
        }
        switch sort {
        case .fresh: return rows
        case .cheap: return rows.filter { !$0.sold }.sorted { $0.price < $1.price }
        case .long: return rows.filter { !$0.sold }.sorted { $0.endDate > $1.endDate }
        }
    }
    private var clubs: [String] { Names.clubOrder.filter { code in store.listings.contains { $0.club == code } } }
    private var cities: [String] { Array(Set(store.listings.map(\.city))).sorted { Names.city($0) < Names.city($1) } }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    filters
                    if !store.loaded { ProgressView().padding(.top, 80) }
                    else if store.failed && store.listings.isEmpty { Offline { await store.loadCatalog() } }
                    else if shown.isEmpty {
                        ContentUnavailableView(onlyFavourites ? L("В избранном пока пусто", "Сараланганлар ҳозирча бўш") : L("Ничего не нашлось", "Ҳеч нарса топилмади"),
                                               systemImage: onlyFavourites ? "heart" : "magnifyingglass",
                                               description: Text(onlyFavourites ? L("Нажмите на сердечко в объявлении", "Эълондаги юракчани босинг") : L("Измените фильтры", "Филтрларни ўзгартиринг")))
                    }
                    ForEach(shown) { item in NavigationLink(value: item) { Ticket(item: item) }.buttonStyle(.plain) }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle(L("Абонементы", "Абонементлар"))
            .navigationDestination(for: Listing.self) { ListingView(item: $0) }
            .navigationDestination(isPresented: $showAlerts) { AlertsView() }
            .toolbar {
                Button { showAlerts = true } label: { Image(systemName: "bell") }.accessibilityLabel(L("Уведомить о новых", "Янгиларидан хабар бериш"))
                Button { onlyFavourites.toggle() } label: { Image(systemName: onlyFavourites ? "heart.fill" : "heart") }
                    .accessibilityLabel(L("Избранное", "Сараланганлар"))
            }
            .refreshable { await store.loadCatalog() }
            .task {
                if !store.loaded { await store.loadCatalog() }
                #if DEBUG
                let id = UserDefaults.standard.integer(forKey: "openListing")
                if id > 0, path.isEmpty, let x = id == 1 ? store.listings.first : store.listings.first(where: { $0.id == id }) { path = [x] }
                #endif
            }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Menu {
                    Picker("", selection: $sort) {
                        Text(L("Сначала новые", "Аввал янгилари")).tag(Sort.fresh)
                        Text(L("Сначала дешевле", "Аввал арзонлари")).tag(Sort.cheap)
                        Text(L("Дольше срок", "Муддати узунроқ")).tag(Sort.long)
                    }
                } label: { Chip(text: [.fresh: L("Новые", "Янги"), .cheap: L("Дешевле", "Арзон"), .long: L("Дольше", "Узоқ")][sort]!, on: sort != .fresh) }
                Menu {
                    Picker("", selection: $city) {
                        Text(L("Все города", "Барча шаҳарлар")).tag("")
                        ForEach(cities, id: \.self) { Text(Names.city($0)).tag($0) }
                    }
                } label: { Chip(text: city.isEmpty ? L("Город", "Шаҳар") : Names.city(city), on: !city.isEmpty) }
                if clubs.count > 1 {
                    Menu {
                        Picker("", selection: $club) {
                            Text(L("Все клубы", "Барча клублар")).tag("")
                            ForEach(clubs, id: \.self) { Text(Names.club($0)).tag($0) }
                        }
                    } label: { Chip(text: club.isEmpty ? L("Клуб", "Клуб") : Names.club(club), on: !club.isEmpty) }
                }
            }
        }.scrollIndicators(.hidden).scrollClipDisabled()
    }
}

struct Chip: View {
    let text: String, on: Bool
    var body: some View {
        HStack(spacing: 5) { Text(text); Image(systemName: "chevron.down").font(.caption2.bold()) }
            .font(.subheadline.weight(.medium)).padding(.horizontal, 14).padding(.vertical, 11)
            .foregroundStyle(on ? Color.onAccent : Color.primary)
            .background(on ? Color.accent : Color.surface, in: .capsule)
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
    var body: some View {
        HStack(spacing: 7) {
            Group {
                if club == "1fit" { Image("club-1fit").resizable().scaledToFit().padding(.horizontal, 1).frame(width: 24, height: 24).background(Color(red: 0.2, green: 0.28, blue: 0.96)) }
                else if Names.clubs[club] != nil { Image("club-\(club)").resizable().scaledToFill() }
                else { Color.line }
            }.frame(width: 24, height: 24).clipShape(.circle).accessibilityHidden(true)
            Text(Names.club(club)).font(.subheadline.weight(.semibold))
        }
    }
}

/// A ticket: what it is on the left, the price on the tear-off stub.
struct TicketShape<Main: View>: View {
    let price: Int
    @ViewBuilder let main: Main
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) { main }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text(money(price)).font(.display(.title3)).lineLimit(1).minimumScaleFactor(0.7)
                Text(L("сум", "сўм")).font(.caption).foregroundStyle(Color.hint)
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
        .clipShape(.rect(cornerRadius: 20)).contentShape(.rect)
    }
    private var notch: some View { Circle().fill(Color.page).frame(width: 14, height: 14) }
    private struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { $0.move(to: .init(x: r.midX, y: r.minY)); $0.addLine(to: .init(x: r.midX, y: r.maxY)) } }
    }
}

struct Ticket: View {
    let item: Listing
    var body: some View {
        TicketShape(price: item.price) {
            ClubTag(club: item.club)
            Text(item.title).font(.headline)
            Text([Names.city(item.city), item.end.map { L("до \(Day.text($0))", "\(Day.text($0)) гача") }].compactMap { $0 }.joined(separator: " · "))
                .font(.footnote).foregroundStyle(Color.hint)
            if item.sold { Badge(text: L("Продано", "Сотилди"), lime: false) }
            else if let saving = item.monthCost?.saving { Badge(text: L("Выгода \(saving)%", "\(saving)% фойда"), lime: true) }
        }
        .opacity(item.sold ? 0.6 : 1).accessibilityElement(children: .combine)
    }
}

struct Badge: View {
    let text: String, lime: Bool
    var body: some View {
        Text(text).font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundStyle(lime ? Color.ink : Color.primary).background(lime ? Color.lime : Color.page, in: .capsule)
    }
}
