import SwiftUI

struct FoodView: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if !store.foodLoaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    else if store.foodFailed && store.kitchens == nil { Offline { await store.loadFood() } }
                    ForEach(store.kitchens?.partners ?? []) { kitchen in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                if kitchen.logo != nil { Remote(path: kitchen.logo).frame(width: 44, height: 44).clipShape(.circle) }
                                Text(kitchen.name).font(.display(.title3))
                            }
                            Text(kitchen.about).font(.subheadline).foregroundStyle(Color.hint)
                        }.card()
                        ForEach(Array(kitchen.programs.enumerated()), id: \.offset) { i, dish in
                            NavigationLink(value: KitchenDish(kitchen: kitchen, dish: dish, photo: photo(kitchen, i))) {
                                FoodRow(photo: photo(kitchen, i), name: dish.name, detail: dish.energy, price: dish.price)
                            }.buttonStyle(.plain)
                        }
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
                            Button { openURL(Links.food) } label: {
                                TicketShape(price: s.total) {
                                    Text(s.partnerName).font(.subheadline.weight(.semibold))
                                    Text(L("Осталось \(s.days) дн.", "\(s.days) кун қолди")).font(.headline)
                                    Text(s.program).font(.footnote).foregroundStyle(Color.hint)
                                    if s.off > 0 { Badge(text: L("Дешевле на \(s.off)%", "\(s.off)% арзон"), lime: true) }
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle(L("Питание", "Овқатланиш"))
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

struct FoodRow: View {
    let photo: String?, name: String, detail: String?, price: Int
    var body: some View {
        HStack(spacing: 14) {
            Remote(path: photo).frame(width: 92, height: 92).clipShape(.rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.headline)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Color.hint) }
                if price > 0 { Text(L("\(sum(price)) в день", "кунига \(sum(price))")).font(.subheadline.weight(.semibold)) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color.hint).accessibilityHidden(true)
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
                    Text(days < 5 ? L("дня", "кун") : L("дней", "кун")).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Color.ink : Color.hint)
                }
                Label(perk, systemImage: icon).font(.footnote.weight(.semibold)).frame(maxHeight: .infinity, alignment: .topLeading)
                Text(sum(total)).font(.footnote.weight(on ? .bold : .regular))
            }
            .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(on ? Color.ink : Color.primary)
            .background(on ? Color.lime : Color.surface, in: .rect(cornerRadius: 20))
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
                Color.clear.frame(height: 230).overlay { Remote(path: photo) }.clipShape(.rect(cornerRadius: 20))
                Text(title).font(.display(.title2))
                content
            }.padding(16)
        }
        .background(Color.page).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button { openURL(link) } label: { Label(L("Заказать в Telegram", "Telegram'да буюртма бериш"), systemImage: "paperplane.fill") }.buttonStyle(MainButton())
                Text(L("Срок и адрес выберете там же", "Муддат ва манзилни ўша ерда танлайсиз")).font(.caption).foregroundStyle(Color.hint)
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
                    }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 20))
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
            }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 20))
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
