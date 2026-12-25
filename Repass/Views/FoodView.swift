import SwiftUI

struct FoodView: View {
    @Environment(Store.self) private var store
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    BrandBar {}
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("СПОРТПИТ", "СПОРТ ОВҚАТИ")).font(.display(.callout, for: L("", "ОВҚАТ"))).tracking(0.6).foregroundStyle(Color.lime).padding(.horizontal, 11).padding(.vertical, 4).background(Color.ink, in: .capsule)
                        PageTitle(L("Правильное питание с доставкой", "Тўғри овқат, етказиб бериш билан"))
                    }
                    if !store.foodLoaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    else if store.foodFailed && store.kitchens == nil { Offline { await store.loadFood() } }
                    ForEach(store.kitchens?.partners ?? []) { kitchen in
                        KitchenCover(kitchen: kitchen)
                        if let quotes = kitchen.programs.first?.quotes, !quotes.isEmpty { Perks(quotes: quotes) }
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                ForEach(Array(kitchen.programs.enumerated()), id: \.offset) { i, dish in
                                    NavigationLink(value: KitchenDish(kitchen: kitchen, dish: dish, photo: photo(kitchen, i))) { DishCard(photo: photo(kitchen, i), dish: dish) }.buttonStyle(.plain)
                                }
                            }
                        }.scrollIndicators(.hidden).scrollClipDisabled()
                        if let clips = kitchen.clips, !clips.isEmpty {
                            SectionTitle(L("Блюда кухни", "Ошхона таомлари"))
                            ClipRail(clips: clips)
                        }
                        Text(kitchen.about).font(.app(.footnote)).foregroundStyle(Color.hint).padding(.horizontal, 4)
                    }
                    if !store.programs.isEmpty {
                        SectionTitle("SportFit")
                        ForEach(store.programs) { p in
                            NavigationLink(value: p) {
                                FoodRow(photo: "/food/cards/\(p.photo).jpg", name: p.name, detail: "\(money(p.kcal)) \(L("ккал", "ккал"))", price: p.perDay)
                            }.buttonStyle(.plain)
                        }
                    }
                    if let sales = store.kitchens?.sales, !sales.isEmpty {
                        SectionTitle(L("Продают остаток питания", "Қолган кунлар сотувда"))
                        ForEach(sales) { s in
                            FoodSaleRow(sale: s)
                        }
                    }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .mainPage()
            .navigationDestination(for: KitchenDish.self) { DishView(item: $0) }
            .navigationDestination(for: Program.self) { ProgramView(program: $0) }
            .refreshable { await store.loadFood() }
            .task {
                if !store.foodLoaded || store.foodFailed { await store.loadFood() }
                #if DEBUG
                if UserDefaults.standard.bool(forKey: "openDish"), path.isEmpty, let k = store.kitchens?.partners.first, let d = k.programs.first {
                    path.append(KitchenDish(kitchen: k, dish: d, photo: photo(k, 0)))
                }
                #endif
            }
        }
    }
    private func photo(_ k: Partner, _ i: Int) -> String? { k.dishes.isEmpty ? k.cover : k.dishes[i % k.dishes.count] }
}

struct KitchenDish: Hashable { let kitchen: Partner; let dish: Partner.Dish; let photo: String? }

struct KitchenCover: View {
    let kitchen: Partner
    private var from: Int? { kitchen.programs.map(\.price).filter { $0 > 0 }.min() }
    var body: some View {
        Color.clear.frame(height: 260).overlay { Remote(path: kitchen.cover ?? kitchen.dishes.first) }
            .overlay { LinearGradient(colors: [.clear, .clear, Color.ink.opacity(0.92)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 12) {
                    if kitchen.logo != nil { Remote(path: kitchen.logo).frame(width: 60, height: 60).clipShape(.circle).overlay { Circle().strokeBorder(.white, lineWidth: 1.5) } }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kitchen.name).font(.display(.title2)).foregroundStyle(.white)
                        if let from { Text(L("от \(sum(from))/день", "кунига \(sum(from))дан")).font(.app(.subheadline).weight(.semibold)).foregroundStyle(Color.lime) }
                    }
                }.padding(16)
            }.clipShape(.rect(cornerRadius: 18)).accessibilityElement(children: .combine)
    }
}
/// Somebody's remaining days of a kitchen's food; bought in the bot.
struct FoodSaleRow: View {
    let sale: FoodSale
    @Environment(\.openURL) private var openURL
    var body: some View {
        Button { openURL(Links.food) } label: {
            TicketShape(price: sale.total) {
                Text(sale.partnerName).font(.app(.subheadline).weight(.semibold))
                Text(L("Осталось \(sale.days) дн.", "\(sale.days) кун қолди")).font(.app(.headline))
                Text(sale.program).font(.app(.footnote)).foregroundStyle(Color.hint)
                if sale.off > 0 { Badge(text: L("Дешевле на \(sale.off)%", "\(sale.off)% арзон"), lime: true) }
            }
        }.buttonStyle(.plain)
    }
}
/// What the days bring, two in a row: a big figure and a few words.
struct Perks: View {
    let quotes: [Partner.Quote]
    private var items: [(icon: String, big: String, small: String)] {
        quotes.compactMap { q in
            if q.percent > 0 { return ("percent", "−\(q.percent)%", L("скидка на \(q.days) пробных дня", "\(q.days) синов кунига чегирма")) }
            if q.cashback > 0 { return ("dollarsign.circle", "+" + money(q.cashback), L("сум кэшбэк за \(q.days) дней", "сўм кешбэк, \(q.days) кун учун")) }
            if q.giftDays > 0 { return ("gift", L("+\(q.giftDays) день", "+\(q.giftDays) кун"), L("в подарок за \(q.days) дней", "совға, \(q.days) кун учун")) }
            return nil
        } + [("shippingbox", "0 " + L("сум", "сўм"), L("доставка по Ташкенту", "Тошкент бўйлаб етказиш"))]
    }
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            ForEach(items, id: \.big) { x in
                HStack(spacing: 10) {
                    Image(systemName: x.icon).font(.system(size: 16, weight: .medium)).frame(width: 38, height: 38).background(Color.tint, in: .rect(cornerRadius: 11)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.big).font(.display(.callout)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(x.small).font(.app(.caption)).foregroundStyle(Color.hint).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }.padding(12).frame(maxHeight: .infinity).background(Color.surface, in: .rect(cornerRadius: 18)).accessibilityElement(children: .combine)
            }
        }
    }
}
struct DishCard: View {
    let photo: String?, dish: Partner.Dish
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Remote(path: photo).frame(width: 164, height: 164).clipped()
            VStack(alignment: .leading, spacing: 3) {
                Text(dish.name).font(.app(.headline)).lineLimit(2, reservesSpace: true)
                Text(dish.energy ?? " ").font(.app(.footnote)).foregroundStyle(Color.hint)
                Text(sum(dish.price)).font(.app(.subheadline).weight(.semibold))
            }.padding(12)
        }.frame(width: 164).background(Color.surface).clipShape(.rect(cornerRadius: 18)).contentShape(.rect).accessibilityElement(children: .combine)
    }
}

struct FoodRow: View {
    let photo: String?, name: String, detail: String?, price: Int
    var body: some View {
        HStack(spacing: 14) {
            Remote(path: photo).frame(width: 92, height: 92).clipShape(.rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.app(.headline))
                if let detail { Text(detail).font(.app(.subheadline)).foregroundStyle(Color.hint) }
                if price > 0 { Text(L("\(sum(price)) в день", "кунига \(sum(price))")).font(.app(.subheadline).weight(.semibold)) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.app(.footnote).bold()).foregroundStyle(Color.hint).accessibilityHidden(true)
        }.card(12).contentShape(.rect).accessibilityElement(children: .combine)
    }
}

/// How many days: a tile each — the number, what it brings, the sum.
struct DayTile: View {
    let days: Int, icon: String, perk: String, total: Int, on: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(days)").font(.display(.title))
                    Text(days < 5 ? L("дня", "кун") : L("дней", "кун")).font(.app(.subheadline).weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Color.ink : Color.hint)
                }
                Label(perk, systemImage: icon).font(.app(.footnote).weight(.semibold)).frame(maxHeight: .infinity, alignment: .topLeading)
                Text(sum(total)).font(.app(.footnote).weight(on ? .bold : .regular))
            }
            .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(on ? Color.ink : Color.primary)
            .background(on ? Color.lime : Color.surface, in: .rect(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct FoodPage<Content: View>: View {
    let photo: String?, title: String, link: URL
    @ViewBuilder let content: Content
    @Environment(\.openURL) private var openURL
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Color.clear.frame(height: 230).overlay { Remote(path: photo) }.clipShape(.rect(cornerRadius: 18))
                Text(title).font(.display(.title2, for: title))
                content
            }.padding(16)
        }
        .background(Color.page).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button { openURL(link) } label: { Label(L("Заказать в Telegram", "Telegram'да буюртма бериш"), systemImage: "paperplane.fill") }.buttonStyle(MainButton())
                Text(L("Срок и адрес выберете там же", "Муддат ва манзилни ўша ерда танлайсиз")).font(.app(.caption)).foregroundStyle(Color.hint)
            }.padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
        }
    }
}

struct DishView: View {
    let item: KitchenDish
    @State private var days = 10
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    var body: some View {
        FoodPage(photo: item.photo, title: item.dish.name, link: Links.food) {
            Text([item.kitchen.name, item.dish.energy].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(Color.hint)
            if let quotes = item.dish.quotes, !quotes.isEmpty {
                SectionTitle(L("Сколько стоит", "Нархи қанча"))
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(quotes) { q in DayTile(days: q.days, icon: q.perk.icon, perk: q.perk.text, total: q.total, on: q.days == days) { days = q.days } }
                }
                if let q = quotes.first(where: { $0.days == days }) {
                    VStack(spacing: 0) {
                        InfoRow(name: L("Выходит за день", "Бир кунига"), value: sum(q.total / (q.days + q.giftDays)))
                        Divider()
                        InfoRow(name: L("Доставка", "Етказиш"), value: L("бесплатно", "бепул"))
                    }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
                }
            }
        }
    }
}

struct ProgramView: View {
    let program: Program
    @State private var days = 7
    private var lengths: [Int] { program.prices.keys.compactMap(Int.init).sorted() }
    var body: some View {
        FoodPage(photo: "/food/cards/\(program.photo).jpg", title: program.name, link: Links.program(program.code)) {
            Text(program.desc).foregroundStyle(Color.hint)
            VStack(spacing: 0) {
                InfoRow(name: L("Калории", "Калория"), value: "\(money(program.kcal)) \(L("ккал", "ккал"))"); Divider()
                InfoRow(name: L("Приёмов пищи", "Овқатланиш сони"), value: "\(program.meals)"); Divider()
                InfoRow(name: L("Белки / жиры / углеводы", "Оқсил / ёғ / углевод"), value: "\(program.protein) / \(program.fat) / \(program.carbs) \(L("г", "г"))")
            }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
            SectionTitle(L("Сколько стоит", "Нархи қанча"))
            ForEach(lengths, id: \.self) { n in
                if let p = program.prices["\(n)"] {
                    DayTile(days: n, icon: p.discount > 0 ? "percent" : "shippingbox",
                            perk: p.discount > 0 ? L("Скидка \(p.discount)%", "\(p.discount)% чегирма") : L("Без скидки", "Чегирмасиз"), total: p.total, on: n == days) { days = n }
                }
            }
        }
    }
}
