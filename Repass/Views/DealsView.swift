import SwiftUI

struct DealsView: View {
    @Environment(Account.self) private var account
    private var empty: Bool { account.offers.isEmpty && account.deals.isEmpty }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    BrandBar {}
                    PageTitle(L("Сделки", "Битимлар"))
                    if !account.signedIn {
                        NeedLogin(title: L("Ваши сделки", "Битимларингиз"), icon: "bubble.left.and.bubble.right",
                                  text: L("Предложите продавцу свою цену. Ответ и сделка появятся здесь.", "Сотувчига ўз нархингизни таклиф қилинг. Жавоб ва битим шу ерда кўринади.")).padding(.top, 40)
                    } else if !account.loaded { ProgressView().padding(.top, 80) }
                    else if account.failed && empty { Offline { await account.refresh() } }
                    else if empty {
                        ContentUnavailableView(L("Пока ничего нет", "Ҳозирча ҳеч нарса йўқ"), systemImage: "bubble.left.and.bubble.right",
                                               description: Text(L("Откройте абонемент и нажмите «Предложить цену»", "Абонементни очиб, «Нарх таклиф қилиш»ни босинг"))).padding(.top, 40)
                    } else {
                        if !account.deals.isEmpty { SectionTitle(L("Безопасные сделки", "Хавфсиз битимлар")) }
                        ForEach(account.deals) { d in
                            NavigationLink { DealView(id: d.id) } label: { DealRow(listing: d.listing, side: d.side, price: d.price, status: Say.status(deal: d), waiting: d.waiting) }.buttonStyle(.plain)
                        }
                        if !account.offers.isEmpty { SectionTitle(L("Предложения цены", "Нарх таклифлари")) }
                        ForEach(account.offers) { o in
                            NavigationLink { OfferView(id: o.id) } label: { DealRow(listing: o.listing, side: o.side, price: o.price, status: Say.status(offer: o), waiting: o.waiting) }.buttonStyle(.plain)
                        }
                    }
                    if account.signedIn && !account.mine.isEmpty {
                        SectionTitle(L("Мои объявления", "Менинг эълонларим"))
                        ForEach(account.mine) { x in
                            NavigationLink { MyListingsView() } label: {
                                TicketShape(price: x.price) {
                                    ClubTag(club: x.club)
                                    Text(L("Объявление №\(x.id)", "№\(x.id) эълон")).font(.app(.headline))
                                    Text(Names.city(x.city) + (Day.parse(x.endDate).map { L(" · до \(Day.text($0))", " · \(Day.text($0)) гача") } ?? "")).font(.app(.footnote)).foregroundStyle(Color.hint)
                                    Badge(text: MyListingsView.status(x.status), lime: x.status == "approved")
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                }.frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.bottom, 24)
            }
            .mainPage()
            .refreshable { await account.refresh(); try? await account.loadMine() }
            .task(id: account.signedIn) { await account.refresh(); if account.signedIn { try? await account.loadMine() } }
        }
    }
}

struct DealRow: View {
    let listing: Listing
    let side: String, price: Int, status: String, waiting: Bool
    var body: some View {
        TicketShape(price: price) {
            ClubTag(club: listing.club)
            Text(side == "seller" ? L("Вы продаёте", "Сиз сотяпсиз") : L("Вы покупаете", "Сиз сотиб оляпсиз")).font(.app(.headline))
            Text(L("Объявление №\(listing.id) · \(Names.city(listing.city))", "№\(listing.id) эълон · \(Names.city(listing.city))")).font(.app(.footnote)).foregroundStyle(Color.hint)
            Badge(text: status, lime: waiting)
        }.accessibilityElement(children: .combine)
    }
}

/// What happens now, in the words of the side that reads it.
enum Say {
    static func status(offer o: Offer) -> String {
        switch o.status {
        case "open": o.waiting ? L("Ответьте на цену", "Нархга жавоб беринг") : L("Ждём ответа", "Жавоб кутяпмиз")
        case "agreed": L("Договорились", "Келишилди")
        case "declined": L("Отказ", "Рад этилди")
        default: L("Закрыто", "Ёпилган")
        }
    }
    static func text(offer o: Offer) -> String {
        switch o.state {
        case "answer_seller": L("Покупатель предлагает эту цену. Согласитесь или назовите свою.", "Харидор шу нархни таклиф қиляпти. Рози бўлинг ёки ўз нархингизни айтинг.")
        case "answer_buyer": L("Продавец предлагает эту цену. Согласитесь или назовите свою.", "Сотувчи шу нархни таклиф қиляпти. Рози бўлинг ёки ўз нархингизни айтинг.")
        case "wait_seller": L("Ждём ответа покупателя. Пришлём уведомление.", "Харидор жавобини кутяпмиз. Билдиришнома юборамиз.")
        case "wait_buyer": L("Ждём ответа продавца. Пришлём уведомление.", "Сотувчи жавобини кутяпмиз. Билдиришнома юборамиз.")
        case "agreed_buyer": L("Цена согласована. Не переводите деньги продавцу до переоформления. Безопаснее через Repass.", "Нарх келишилди. Қайта расмийлаштирилгунча сотувчига пул ўтказманг. Repass орқали хавфсизроқ.")
        case "agreed_seller": L("Цена согласована. Покупатель может начать безопасную сделку: деньги будут у оператора Repass.", "Нарх келишилди. Харидор хавфсиз битимни бошлаши мумкин: пул Repass операторида туради.")
        case "declined": L("От этой цены отказались.", "Бу нарх рад этилди.")
        default: L("На предложение не ответили за 24 часа, или абонемент больше не продаётся.", "Таклифга 24 соат ичида жавоб берилмади ёки абонемент энди сотилмаяпти.")
        }
    }
    /// Agreed, nothing asked for yet: two short steps, as in the bot.
    static func next(offer o: Offer) -> [String] {
        o.side == "buyer" ? [
            L("Нажмите «Начать безопасную сделку». Когда продавец подтвердит, переведите деньги оператору Repass.", "«Хавфсиз битимни бошлаш» тугмасини босинг. Сотувчи тасдиқлагач, пулни Repass операторига ўтказинг."),
            L("Продавец переоформит абонемент на вас и только после этого получит деньги.", "Сотувчи абонементни номингизга ўтказади ва пулни фақат шундан кейин олади."),
        ] : [
            L("Покупатель отправит заявку на безопасную сделку — подтвердите её. Придёт уведомление.", "Харидор хавфсиз битим сўровини юборади — уни тасдиқланг. Билдиришнома келади."),
            L("Когда деньги будут у Repass, переоформите абонемент на покупателя и получите \(sum(o.fees?.safe?.net ?? o.price)).", "Пул Repassга тушгач, абонементни харидорга қайта расмийлаштиринг ва \(sum(o.fees?.safe?.net ?? o.price)) олинг."),
        ]
    }
    static func status(deal d: Deal) -> String {
        switch d.status {
        case "requested": d.waiting ? L("Ответьте на заявку", "Сўровга жавоб беринг") : L("Ждём продавца", "Сотувчини кутяпмиз")
        case "accepted": L("Ждём оплату", "Тўловни кутяпмиз")
        case "paid": L("Переоформление", "Қайта расмийлаштириш")
        case "done": L("Завершена", "Якунланди")
        case "declined": L("Отказ", "Рад этилди")
        default: L("Отменена", "Бекор қилинди")
        }
    }
    static func text(deal d: Deal) -> String {
        let seller = d.side == "seller"
        switch d.status {
        case "requested": return seller
            ? L("Покупатель заплатит оператору Repass. Вы получите деньги, когда переоформите абонемент.", "Харидор пулни Repass операторига тўлайди. Абонементни қайта расмийлаштирганингиздан кейин пул оласиз.")
            : L("Ждём согласия продавца. Пришлём уведомление.", "Сотувчи розилигини кутяпмиз. Билдиришнома юборамиз.")
        case "accepted": return seller
            ? L("Вы согласились. Ждём, пока покупатель заплатит оператору. Объявление пока скрыто из каталога.", "Сиз рози бўлдингиз. Харидор операторга тўлашини кутяпмиз. Эълон ҳозирча каталогда кўринмайди.")
            : L("Продавец согласен. Напишите оператору: он пришлёт реквизиты для оплаты \(sum(d.total)). Не переводите деньги продавцу.", "Сотувчи рози. Операторга ёзинг: у \(sum(d.total)) тўлаш учун реквизитларни юборади. Сотувчига пул ўтказманг.")
        case "paid": return seller
            ? L("Деньги у оператора. Переоформите абонемент на покупателя, и вы получите \(sum(d.net ?? d.price)).", "Пул операторда. Абонементни харидор номига ўтказинг ва \(sum(d.net ?? d.price)) оласиз.")
            : L("Оператор получил деньги. Продавец переоформляет абонемент на вас.", "Оператор пулни олди. Сотувчи абонементни номингизга ўтказяпти.")
        case "done": return seller ? L("Готово: \(sum(d.net ?? d.price)) выплачено вам.", "Тайёр: \(sum(d.net ?? d.price)) сизга тўланди.") : L("Готово: абонемент ваш.", "Тайёр: абонемент сизники.")
        case "declined": return L("Продавец отказался от безопасной сделки.", "Сотувчи хавфсиз битимни рад этди.")
        default: return L("Сделка отменена. Если вы уже заплатили, оператор вернёт деньги.", "Битим бекор қилинди. Тўлаб бўлган бўлсангиз, оператор пулни қайтаради.")
        }
    }
}

/// The club, the term and the sum on a lime ticket, as on the listing's own page.
private struct Head: View {
    let listing: Listing, caption: String, price: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { ClubTag(club: listing.club); Spacer(); Text("№\(listing.id)").font(.app(.subheadline)).foregroundStyle(Color.hint) }
            VStack(alignment: .leading, spacing: 4) {
                Text(caption).font(.app(.subheadline).weight(.medium)).opacity(0.7)
                BigSum(value: price)
                Text(listing.title).font(.app(.subheadline).weight(.medium))
            }.foregroundStyle(Color.ink).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Color.lime, in: .rect(cornerRadius: 18))
        }
    }
}

/// Whose move it is and what to do, on a light green card.
struct Callout: View {
    let title: String, status: String, text: String
    var bad = false
    var steps: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(title) · \(status)").font(.app(.headline))
            if steps.isEmpty { Text(text).font(.app(.subheadline)).fixedSize(horizontal: false, vertical: true) }
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text("\(i + 1).").fontWeight(.bold); Text(step).fixedSize(horizontal: false, vertical: true) }.font(.app(.subheadline))
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(bad ? Color.badTint : Color.tint, in: .rect(cornerRadius: 18)).accessibilityElement(children: .combine)
    }
}

struct ContactCard: View {
    let title: String
    let contact: Contact
    var listing: Int?
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    private var phone: URL? { contact.phone.flatMap { $0.isEmpty ? nil : URL(string: "tel:" + $0.filter { "+0123456789".contains($0) }) } }
    private var chat: URL? { contact.username.flatMap { $0.isEmpty ? nil : URL(string: "https://t.me/\($0)") } }
    @ViewBuilder var body: some View {
        SectionTitle(title)
        VStack(spacing: 0) {
            InfoRow(name: L("Имя", "Исм"), value: contact.name?.isEmpty == false ? contact.name! : L("Без имени", "Исмсиз"))
            if phone != nil { Divider(); InfoRow(name: L("Телефон", "Телефон"), value: contact.phone!).textSelection(.enabled) }
            if chat != nil { Divider(); InfoRow(name: "Telegram", value: "@" + contact.username!) }
            if phone != nil || chat != nil { HStack(spacing: 10) {
                if let phone { button(L("Позвонить", "Қўнғироқ"), "phone.fill", "call", phone) }
                if let chat { button(L("Написать", "Ёзиш"), "paperplane.fill", "telegram", chat) }
            }.padding(.vertical, 12) }
            if phone == nil && chat == nil {
                Text(L("Написать можно через бота Repass в Telegram.", "Telegram'даги Repass боти орқали ёзиш мумкин.")).font(.app(.footnote)).foregroundStyle(Color.hint).padding(.bottom, 12)
            }
        }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
    }
    private func button(_ text: String, _ icon: String, _ action: String, _ url: URL) -> some View {
        Button { if let listing { account.tapped(action, listing: listing) }; openURL(url) } label: {
            Label(text, systemImage: icon).font(.app(.subheadline).weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Color.tint, in: .capsule).foregroundStyle(Color.primary)
        }.buttonStyle(.plain)
    }
}

/// The plain second button under the main one.
struct SideButton: View {
    let text: String
    var role: ButtonRole?
    let action: () -> Void
    init(_ text: String, role: ButtonRole? = nil, action: @escaping () -> Void) { self.text = text; self.role = role; self.action = action }
    var body: some View {
        Button(role: role, action: action) { Text(text).font(.app(.headline)).frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12)
            .overlay { Capsule().strokeBorder(Color.line, lineWidth: 1.5) }.contentShape(.capsule) }.buttonStyle(.plain)
            .foregroundStyle(role == .destructive ? Color.danger : Color.primary)
    }
}

/// One thing at a time: runs it, shows the wheel, says what went wrong.
@MainActor @Observable
final class Work {
    var busy = false
    var problem: String?
    func run(_ work: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            do { try await work() } catch { if !(error is CancellationError) { problem = error.localizedDescription } }
            busy = false
        }
    }
}
extension View {
    func working(_ work: Work) -> some View {
        disabled(work.busy)
            .overlay { if work.busy { ProgressView().controlSize(.large) } }
            .alert(L("Не получилось", "Бўлмади"), isPresented: Binding { work.problem != nil } set: { if !$0 { work.problem = nil } }) { Button("OK") {} } message: { Text(work.problem ?? "") }
    }
}

struct OfferView: View {
    let id: Int
    @Environment(Account.self) private var account
    @State private var work = Work()
    @State private var countering = false
    @State private var refusing = false
    @State private var accepting = false
    @State private var starting = false
    @State private var started: Deal?
    @State private var next: Int? // a new price after a «no» is a new offer
    private var current: Int { next ?? id }
    private var offer: Offer? { account.offers.first { $0.id == current } }
    private var deal: Deal? { offer.flatMap { o in account.deals.first { $0.listing.id == o.listing.id && ["requested", "accepted", "paid", "done"].contains($0.status) } } }

    var body: some View {
        ScrollView {
            if let o = offer {
                VStack(alignment: .leading, spacing: 12) {
                    Callout(title: o.side == "buyer" ? L("Вы покупаете", "Сиз сотиб оляпсиз") : L("Вы продаёте", "Сиз сотяпсиз"), status: Say.status(offer: o), text: Say.text(offer: o), bad: ["declined", "closed"].contains(o.status),
                            steps: o.status == "agreed" && deal == nil ? Say.next(offer: o) : [])
                    Head(listing: o.listing, caption: o.status == "agreed" ? L("Согласованная цена", "Келишилган нарх") : L("Предложенная цена", "Таклиф қилинган нарх"), price: o.price)
                    if o.price != o.asking { InfoRow(name: L("Цена в объявлении", "Эълондаги нарх"), value: sum(o.asking)).padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18)) }
                    buttons(o)
                    if o.status == "agreed", let safe = o.fees?.safe, let fee = safe.fee, fee > 0 {
                        SectionTitle(L("Безопасная сделка", "Хавфсиз битим"))
                        VStack(spacing: 0) {
                            InfoRow(name: L("Покупатель платит", "Харидор тўлайди"), value: sum(safe.total ?? o.price + fee)); Divider()
                            InfoRow(name: L("Из них сбор Repass", "Шундан Repass йиғими"), value: sum(fee)); Divider()
                            InfoRow(name: L("Продавец получает", "Сотувчи олади"), value: sum(safe.net ?? o.price))
                        }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
                    }
                    if let c = o.side == "buyer" ? o.seller : o.buyer {
                        ContactCard(title: o.side == "buyer" ? L("Продавец", "Сотувчи") : L("Покупатель", "Харидор"), contact: c, listing: o.side == "buyer" ? o.listing.id : nil)
                        if o.side == "buyer" { SafetyNote() }
                    }
                    AboutListing(item: o.listing)
                }.padding(16)
            } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
        }
        .background(Color.page).navigationTitle(L("Предложение цены", "Нарх таклифи")).navigationBarTitleDisplayMode(.inline)
        .working(work)
        .refreshable { _ = try? await account.offer(current) }
        .task { do { _ = try await account.offer(current) } catch { if offer == nil, !(error is CancellationError) { work.problem = error.localizedDescription } } }
        .sheet(isPresented: $countering) { if let o = offer {
            PriceSheet(asking: o.asking, start: o.price) { price in
                if o.can.again { next = try await account.bid(listing: o.listing.id, price: price).id }
                else { _ = try await account.answer(offer: o.id, "counter", price: price) }
            }
        } }
        .confirmationDialog(L("Отказаться от этой цены?", "Бу нархни рад этасизми?"), isPresented: $refusing, titleVisibility: .visible) {
            Button(offer?.can.withdraw == true ? L("Отозвать предложение", "Таклифни қайтариб олиш") : L("Отказаться", "Рад этиш"), role: .destructive) { work.run { _ = try await account.answer(offer: current, "decline") } }
        }
        .alert(L("Согласиться на \(sum(offer?.price ?? 0))?", "\(sum(offer?.price ?? 0))га рози бўласизми?"), isPresented: $accepting) {
            Button(L("Согласиться", "Розиман")) { work.run { _ = try await account.answer(offer: current, "accept") } }
            Button(L("Отмена", "Бекор қилиш"), role: .cancel) {}
        }
        .alert(L("Начать безопасную сделку?", "Хавфсиз битим бошлансинми?"), isPresented: $starting, presenting: offer) { o in
            Button(L("Отправить продавцу", "Сотувчига юбориш")) { work.run { started = try await account.safeDeal(listing: o.listing.id) } }
            Button(L("Отмена", "Бекор қилиш"), role: .cancel) {}
        } message: { o in
            let fee = account.me?.safeFee ?? 0
            Text(fee > 0 ? L("Цена \(sum(o.price)) и сбор Repass \(sum(fee)): всего вы заплатите оператору \(sum(o.price + fee)). Продавец получит деньги после переоформления.", "Нарх \(sum(o.price)) ва Repass йиғими \(sum(fee)): операторга жами \(sum(o.price + fee)) тўлайсиз. Сотувчи пулни қайта расмийлаштирилгандан кейин олади.")
                 : L("Вы заплатите оператору Repass \(sum(o.price)). Продавец получит деньги после переоформления.", "Repass операторига \(sum(o.price)) тўлайсиз. Сотувчи пулни қайта расмийлаштирилгандан кейин олади."))
        }
        .navigationDestination(item: $started) { DealView(id: $0.id) }
    }

    @ViewBuilder private func buttons(_ o: Offer) -> some View {
        if o.can.answer {
            Button(L("Согласиться на \(sum(o.price))", "\(sum(o.price))га рози бўлиш")) { accepting = true }.buttonStyle(MainButton())
            SideButton(L("Назвать свою цену", "Ўз нархимни айтиш")) { countering = true }
            SideButton(L("Отказаться", "Рад этиш"), role: .destructive) { refusing = true }
        } else if o.can.withdraw {
            SideButton(L("Отозвать предложение", "Таклифни қайтариб олиш"), role: .destructive) { refusing = true }
        } else if o.status == "agreed", o.side == "buyer" {
            if let deal {
                NavigationLink(L("Открыть безопасную сделку", "Хавфсиз битимни очиш")) { DealView(id: deal.id) }.buttonStyle(MainButton())
            } else {
                Button(L("Начать безопасную сделку", "Хавфсиз битимни бошлаш")) { account.tapped("safe", listing: o.listing.id); starting = true }.buttonStyle(MainButton())
                Text(L("Если переоформить не получится, вернём всю сумму.", "Қайта расмийлаштириб бўлмаса, бутун суммани қайтарамиз.")).font(.app(.footnote)).foregroundStyle(Color.hint).padding(.horizontal, 4)
            }
        } else if o.can.again {
            Button(L("Предложить другую цену", "Бошқа нарх таклиф қилиш")) { countering = true }.buttonStyle(MainButton())
        }
    }
}

struct DealView: View {
    let id: Int
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @State private var work = Work()
    @State private var quitting = false
    private var deal: Deal? { account.deals.first { $0.id == id } }
    private var support: URL { account.me.flatMap { URL(string: $0.supportUrl) } ?? Links.support }

    var body: some View {
        ScrollView {
            if let d = deal {
                VStack(alignment: .leading, spacing: 12) {
                    Callout(title: d.side == "buyer" ? L("Вы покупаете", "Сиз сотиб оляпсиз") : L("Вы продаёте", "Сиз сотяпсиз"), status: Say.status(deal: d), text: Say.text(deal: d), bad: ["declined", "cancelled"].contains(d.status))
                    Head(listing: d.listing, caption: L("Цена", "Нарх"), price: d.price)
                    if d.side == "buyer" && d.fee > 0 {
                        VStack(spacing: 0) {
                            InfoRow(name: L("Сбор Repass", "Repass йиғими"), value: sum(d.fee)); Divider()
                            InfoRow(name: L("Всего к оплате", "Жами тўлов"), value: sum(d.total))
                        }.padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
                    } else if d.side == "seller", let net = d.net, net != d.price {
                        InfoRow(name: L("Вы получите", "Сиз оласиз"), value: sum(net)).padding(.horizontal, 16).background(Color.surface, in: .rect(cornerRadius: 18))
                    }
                    if d.can.answer {
                        Button(L("Согласиться", "Розиман")) { work.run { _ = try await account.answer(deal: id, "accept") } }.buttonStyle(MainButton())
                        SideButton(L("Отказаться", "Рад этиш"), role: .destructive) { quitting = true }
                    } else if d.status == "accepted" || d.status == "paid" {
                        Button { openURL(support) } label: { Label(L("Написать оператору", "Операторга ёзиш"), systemImage: "paperplane.fill") }.buttonStyle(MainButton())
                    }
                    if d.can.quit { SideButton(L("Отменить сделку", "Битимни бекор қилиш"), role: .destructive) { quitting = true } }
                    SectionTitle(L("Как проходит сделка", "Битим қандай ўтади"))
                    Steps(items: [
                        L("Продавец подтверждает сделку. Объявление на это время скрывается из каталога.", "Сотувчи битимни тасдиқлайди. Шу вақтда эълон каталогдан яширилади."),
                        L("Покупатель переводит \(sum(d.total)) оператору Repass, а не продавцу.", "Харидор \(sum(d.total))ни сотувчига эмас, Repass операторига ўтказади."),
                        L("Продавец переоформляет абонемент на покупателя по правилам клуба.", "Сотувчи абонементни клуб қоидалари бўйича харидорга қайта расмийлаштиради."),
                        L("Оператор передаёт деньги продавцу.", "Оператор пулни сотувчига беради."),
                    ])
                    Text(L("Если переоформить абонемент не получилось, оператор возвращает покупателю всю сумму.", "Абонементни қайта расмийлаштириб бўлмаса, оператор харидорга бутун суммани қайтаради.")).font(.app(.footnote)).foregroundStyle(Color.hint).padding(.horizontal, 4)
                    AboutListing(item: d.listing)
                }.padding(16)
            } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
        }
        .background(Color.page).navigationTitle(L("Безопасная сделка", "Хавфсиз битим")).navigationBarTitleDisplayMode(.inline)
        .working(work)
        .refreshable { _ = try? await account.deal(id) }
        .task { do { _ = try await account.deal(id) } catch { if deal == nil, !(error is CancellationError) { work.problem = error.localizedDescription } } }
        .confirmationDialog(L("Отменить эту сделку?", "Бу битим бекор қилинсинми?"), isPresented: $quitting, titleVisibility: .visible) {
            Button(L("Да, отменить", "Ҳа, бекор қилиш"), role: .destructive) { work.run { _ = try await account.answer(deal: id, deal?.can.answer == true ? "decline" : "quit") } }
        }
    }
}

/// Names a price. An Apple account also leaves a phone the first time: the seller has no other way to reach it.
struct PriceSheet: View {
    let asking: Int
    let start: Int
    let send: (Int) async throws -> Void
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var price: Int?
    @State private var name = ""
    @State private var phone = "+998"
    @State private var work = Work()
    private var needPhone: Bool { account.me.map { $0.apple && $0.phone.isEmpty } ?? false }
    private var ready: Bool { (price ?? 0) > 0 && (price ?? 0) <= asking && (!needPhone || (name.count > 1 && phone.filter(\.isNumber).count >= 12)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Цена в сумах", "Нарх, сўмда"), value: $price, format: .number.grouping(.automatic)).keyboardType(.numberPad).font(.title2.bold())
                    HStack {
                        ForEach([0, 5, 10], id: \.self) { off in
                            let value = off == 0 ? asking : asking * (100 - off) / 100 / 10_000 * 10_000
                            Button(off == 0 ? L("Как в объявлении", "Эълондагидек") : "−\(off)%") { price = value }
                                .font(.app(.subheadline).weight(.medium)).buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary)
                        }
                    }
                } header: { Text(L("Ваша цена", "Нархингиз")) } footer: {
                    Text((price ?? 0) > asking ? L("Не выше цены в объявлении: \(sum(asking)).", "Эълондаги нархдан юқори эмас: \(sum(asking)).") : L("Цена в объявлении \(sum(asking)). На ответ есть 24 часа.", "Эълондаги нарх \(sum(asking)). Жавоб учун 24 соат бор."))
                        .foregroundStyle((price ?? 0) > asking ? Color.danger : Color.hint)
                }
                if needPhone {
                    Section {
                        TextField(L("Имя", "Исм"), text: $name).textContentType(.name)
                        TextField(L("Телефон", "Телефон"), text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                    } header: { Text(L("Как с вами связаться", "Сиз билан қандай боғланиш мумкин")) } footer: { Text(L("Имя и телефон увидит только продавец этого абонемента и операторы Repass.", "Исм ва телефонни фақат шу абонемент сотувчиси ва Repass операторлари кўради.")) }
                }
                Section { Button(L("Отправить", "Юбориш")) { submit() }.buttonStyle(MainButton()).disabled(!ready).opacity(ready ? 1 : 0.4).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            }
            .scrollContentBackground(.hidden).background(Color.page)
            .navigationTitle(L("Предложить цену", "Нарх таклиф қилиш")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Отмена", "Бекор қилиш")) { dismiss() } } }
            .working(work)
        }
        .onAppear { if price == nil { price = start; name = account.me?.name ?? "" } }
    }
    private func submit() {
        guard let price, ready else { return }
        work.run {
            if needPhone { try await account.saveProfile(name: name, phone: phone) }
            try await send(price)
            dismiss()
        }
    }
}
