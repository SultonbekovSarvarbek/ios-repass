import SwiftUI

struct ListingView: View {
    let item: Listing
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(Account.self) private var account
    @State private var details: ListingDetails?
    @State private var sheet: Sheet?
    @State private var needPrice = false
    private enum Sheet: Hashable, Identifiable { case price, offer(Int), deal(Int); var id: Self { self } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ClubTag(club: item.club, verified: item.verified)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.app(.subheadline).weight(.medium)).opacity(0.7)
                    BigSum(value: item.price)
                    if let p = item.payment { Text(p).font(.app(.caption).weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 5).background(Color.ink.opacity(0.1), in: .capsule).padding(.vertical, 2) }
                    if item.installment == nil, let per = item.perMonth { Text(L("≈ \(sum(per)) в месяц", "ойига ≈ \(sum(per))")).font(.app(.subheadline).weight(.medium)) }
                }
                .foregroundStyle(Color.ink).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.lime, in: .rect(cornerRadius: 18))

                if let plan = item.installment, !item.sold { InstallmentNote(plan: plan) }
                ListingRows(item: item)

                if let c = item.monthCost, let fit = c.fitTotal, let saved = c.saved {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Дешевле на \(sum(saved))", "\(sum(saved)) арзонроқ")).font(.app(.headline))
                        Text(L("Такой же срок в 1Fit стоит примерно \(sum(fit))", "1Fit'да шунча муддат тахминан \(sum(fit)) туради")).font(.app(.subheadline))
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
                }
                if let text = details?.extra.description, !text.isEmpty { Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).card() }
                FoodPromo()
                if item.sold {
                    Text(L("Этот абонемент уже продан через Repass. Контакты продавца скрыты.", "Бу абонемент Repass орқали аллақачон сотилди. Сотувчи контактлари яширилган."))
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
                } else if details?.own == true {
                    Text(L("Это ваше объявление. Предложения покупателей придут во вкладку «Сделки».", "Бу сизнинг эълонингиз. Харидорларнинг таклифлари «Битимлар» бўлимига келади.")).card()
                } else {
                    if let seller = details?.extra.seller {
                        ContactCard(title: L("Продавец", "Сотувчи"), contact: seller, listing: item.id)
                    } else if !account.signedIn {
                        SectionTitle(L("Продавец", "Сотувчи"))
                        Button { account.askLogin = true } label: {
                            HStack { Label(L("Показать контакты продавца", "Сотувчи контактларини кўрсатиш"), systemImage: "person.crop.circle"); Spacer(); Image(systemName: "chevron.right").foregroundStyle(Color.hint) }.card()
                        }.buttonStyle(.plain)
                    }
                    safeBox
                    SafetyNote()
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
        .alert(details?.dealPrice != nil ? L("Цена согласована", "Нарх келишилди") : L("Сначала договоритесь о цене", "Аввал нархни келишинг"), isPresented: $needPrice) {
            Button(details?.offer != nil || agreed != nil ? L("Открыть предложение", "Таклифни очиш") : L("Предложить цену", "Нарх таклиф қилиш")) {
                if let id = details?.offer?.id ?? agreed?.id { sheet = .offer(id) } else { sheet = .price }
            }
            Button(L("Отмена", "Бекор қилиш"), role: .cancel) {}
        } message: {
            Text(details?.dealPrice != nil ? L("Безопасная сделка начинается на странице предложения.", "Хавфсиз битим таклиф саҳифасида бошланади.") : L("Предложите цену и дождитесь согласия продавца. После этого можно начать безопасную сделку.", "Нарх таклиф қилинг ва сотувчи розилигини кутинг. Шундан кейин хавфсиз битимни бошлаш мумкин."))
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

    private var agreed: Offer? { account.offers.first { $0.listing.id == item.id && $0.status == "agreed" && $0.side == "buyer" } }
    @ViewBuilder private var mainButton: some View {
        if let deal = details?.deal {
            Button(L("Безопасная сделка", "Хавфсиз битим")) { sheet = .deal(deal.id) }
        } else if let offer = details?.offer {
            Button(L("Моё предложение: \(sum(offer.price))", "Таклифим: \(sum(offer.price))")) { sheet = .offer(offer.id) }
        } else if let price = details?.dealPrice, let agreed {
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

    // «Safe deal through Repass»: first a price the seller agrees to
    @ViewBuilder private var safeBox: some View {
        if let deal = details?.deal {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("Безопасная сделка №\(deal.id)", "Хавфсиз битим №\(deal.id)")).font(.app(.headline))
                Text(Say.text(deal: deal)).font(.app(.subheadline)).fixedSize(horizontal: false, vertical: true)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.tint, in: .rect(cornerRadius: 18))
        } else {
            Button {
                guard account.signedIn else { account.askLogin = true; return }
                account.tapped("safe", listing: item.id)
                needPrice = true
            } label: { Label(L("Безопасная сделка через Repass", "Repass орқали хавфсиз битим"), systemImage: "checkmark.shield") }.buttonStyle(GhostButton())
            VStack(alignment: .leading, spacing: 6) {
                Text(L("Деньги идут оператору Repass, продавец получает их только после переоформления абонемента на вас.", "Пул Repass операторига боради, сотувчи уни фақат абонемент сизнинг номингизга ўтказилгандан кейин олади.") + " " + feeText)
                NavigationLink { SafeDealView() } label: { Text(L("Как это работает", "Бу қандай ишлайди")).underline() }.buttonStyle(.plain).foregroundStyle(Color.primary)
            }.font(.app(.footnote)).foregroundStyle(Color.hint).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
    }
    private var feeText: String {
        guard let fee = account.me?.safeFee else { return L("Сумму сбора покажем до начала сделки.", "Йиғим миқдорини битим бошланишидан олдин кўрсатамиз.") }
        return fee > 0 ? L("Сбор Repass — \(sum(fee)), его платит покупатель сверху цены. Если переоформить не получится, вернём и его.", "Repass йиғими — \(sum(fee)), уни харидор нарх устига тўлайди. Қайта расмийлаштириб бўлмаса, уни ҳам қайтарамиз.") : L("Для покупателя бесплатно.", "Харидор учун бепул.")
    }
}
