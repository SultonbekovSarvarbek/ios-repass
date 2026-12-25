import SwiftUI

struct ListingView: View {
    let item: Listing
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(Account.self) private var account
    @State private var details: ListingDetails?
    @State private var sheet: Sheet?
    private enum Sheet: Hashable, Identifiable { case price, offer(Int), deal(Int); var id: Self { self } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ClubTag(club: item.club)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.subheadline.weight(.medium)).opacity(0.7)
                    Text(sum(item.price)).font(.display(.title)).minimumScaleFactor(0.6).lineLimit(1)
                    if let per = item.perMonth { Text(L("≈ \(sum(per)) в месяц", "ойига ≈ \(sum(per))")).font(.subheadline.weight(.medium)) }
                }
                .foregroundStyle(Color.ink).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.lime, in: .rect(cornerRadius: 20))

                VStack(spacing: 0) { ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    if i > 0 { Divider() }
                    InfoRow(name: row.0, value: row.1)
                } }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 20))

                if let c = item.monthCost, let fit = c.fitTotal, let saved = c.saved {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Дешевле на \(sum(saved))", "\(sum(saved)) арзонроқ")).font(.headline)
                        Text(L("Такой же срок в 1Fit стоит примерно \(sum(fit))", "1Fit'да шунча муддат тахминан \(sum(fit)) туради")).font(.subheadline)
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 20))
                }
                if item.sold {
                    Text(L("Этот абонемент уже продан.", "Бу абонемент сотилган.")).foregroundStyle(Color.hint)
                } else {
                    if let text = details?.extra.description, !text.isEmpty { Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).card() }
                    if details?.own == true {
                        Text(L("Это ваше объявление. Предложения покупателей придут во вкладку «Сделки».", "Бу сизнинг эълонингиз. Харидорларнинг таклифлари «Битимлар» бўлимига келади.")).card()
                    } else if let seller = details?.extra.seller {
                        ContactCard(title: L("Продавец", "Сотувчи"), contact: seller, listing: item.id)
                    } else if !account.signedIn {
                        Button { account.askLogin = true } label: {
                            HStack { Label(L("Показать контакты продавца", "Сотувчи контактларини кўрсатиш"), systemImage: "person.crop.circle"); Spacer(); Image(systemName: "chevron.right").foregroundStyle(Color.hint) }.card()
                        }.buttonStyle(.plain)
                    }
                    if details?.own != true {
                        SectionTitle(L("Как купить", "Қандай сотиб олинади"))
                        Steps(items: [
                            L("Предложите цену. Продавец ответит, и вы получите уведомление.", "Нарх таклиф қилинг. Сотувчи жавоб беради ва сизга билдиришнома келади."),
                            L("Начните безопасную сделку: вы платите оператору Repass, а не продавцу.", "Хавфсиз битимни бошланг: пулни сотувчига эмас, Repass операторига тўлайсиз."),
                            L("Продавец переоформит абонемент на вас и только после этого получит деньги.", "Сотувчи абонементни номингизга ўтказади ва пулни фақат шундан кейин олади."),
                        ])
                    }
                }
            }.padding(16)
        }
        .background(Color.page)
        .navigationTitle(L("Объявление №\(item.id)", "№\(item.id) эълон")).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !item.sold && details?.own != true {
                mainButton.buttonStyle(MainButton()).padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
            }
        }
        .task(id: account.signedIn) { if !item.sold { await load() } }
        .sheet(item: $sheet, onDismiss: { Task { await load() } }) { which in
            switch which {
            case .price: PriceSheet(asking: item.price, start: item.price) { price in _ = try await account.bid(listing: item.id, price: price) }
            case .offer(let id): NavigationStack { OfferView(id: id).toolbar { close } }
            case .deal(let id): NavigationStack { DealView(id: id).toolbar { close } }
            }
        }
        .toolbar {
            Button { store.toggleFavourite(item.id) } label: { Image(systemName: store.favourites.contains(item.id) ? "heart.fill" : "heart") }
                .accessibilityLabel(L("В избранное", "Сараланганларга"))
            Menu {
                Button { openURL(Links.listing(item.id)) } label: { Label(L("Открыть в Telegram", "Telegram'да очиш"), systemImage: "paperplane") }
                ShareLink(item: Links.listing(item.id)) { Label(L("Поделиться", "Улашиш"), systemImage: "square.and.arrow.up") }
                Button { openURL(Links.report(item.id)) } label: { Label(L("Пожаловаться", "Шикоят қилиш"), systemImage: "flag") }
                Button(role: .destructive) { store.hide(item.id); dismiss() } label: { Label(L("Скрыть объявление", "Эълонни яшириш"), systemImage: "eye.slash") }
            } label: { Image(systemName: "ellipsis") }.accessibilityLabel(L("Действия", "Амаллар"))
        }
    }

    @ViewBuilder private var mainButton: some View {
        if let deal = details?.deal {
            Button(L("Безопасная сделка", "Хавфсиз битим")) { sheet = .deal(deal.id) }
        } else if let offer = details?.offer {
            Button(L("Моё предложение: \(sum(offer.price))", "Таклифим: \(sum(offer.price))")) { sheet = .offer(offer.id) }
        } else if let price = details?.dealPrice, let agreed = account.offers.first(where: { $0.listing.id == item.id && $0.status == "agreed" && $0.side == "buyer" }) {
            Button(L("Цена согласована: \(sum(price))", "Нарх келишилди: \(sum(price))")) { sheet = .offer(agreed.id) } // the fee is said there, before a safe deal starts
        } else {
            Button(L("Предложить цену", "Нарх таклиф қилиш")) {
                guard account.signedIn else { account.askLogin = true; return }
                account.tapped("offer", listing: item.id)
                sheet = .price
            }
        }
    }
    private var close: some ToolbarContent { ToolbarItem(placement: .cancellationAction) { Button(L("Закрыть", "Ёпиш")) { sheet = nil } } }
    private func load() async {
        guard account.signedIn else { details = nil; return }
        if let fresh = try? await account.details(item.id) { details = fresh }
    }

    private var rows: [(String, String)] {
        var r = [(L("Город", "Шаҳар"), Names.city(item.city))]
        if let end = item.end { r.append((L("Действует до", "Амал қилади"), Day.text(end))) }
        if let f = item.freezeDays { r.append((L("Заморозка", "Музлатиш"), f > 0 ? L("\(f) дн.", "\(f) кун") : L("нет", "йўқ"))) }
        if let i = item.installment { r.append((L("Рассрочка", "Бўлиб тўлаш"), L("\(i.months) мес. × \(sum(i.monthly))", "\(i.months) ой × \(sum(i.monthly))"))) }
        if item.priceNegotiable { r.append((L("Цена", "Нарх"), L("договорная", "келишилади"))) }
        return r
    }
}
