import SwiftUI

struct ListingView: View {
    let item: Listing
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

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
                    SectionTitle(L("Как купить", "Қандай сотиб олинади"))
                    Steps(items: [
                        L("Откройте объявление в Telegram: там контакты продавца и можно предложить свою цену.", "Эълонни Telegram'да очинг: у ерда сотувчи контактлари бор, ўз нархингизни таклиф қилишингиз мумкин."),
                        L("Выберите безопасную сделку: деньги хранит оператор Repass, а не продавец.", "Хавфсиз битимни танланг: пул сотувчида эмас, Repass операторида туради."),
                        L("Продавец переоформит абонемент на вас и только после этого получит деньги.", "Сотувчи абонементни номингизга ўтказади ва пулни фақат шундан кейин олади."),
                    ])
                }
            }.padding(16)
        }
        .background(Color.page)
        .navigationTitle(L("Объявление №\(item.id)", "№\(item.id) эълон")).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !item.sold {
                Button { openURL(Links.listing(item.id)) } label: { Label(L("Открыть в Telegram", "Telegram'да очиш"), systemImage: "paperplane.fill") }
                    .buttonStyle(MainButton()).padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
            }
        }
        .toolbar {
            Button { store.toggleFavourite(item.id) } label: { Image(systemName: store.favourites.contains(item.id) ? "heart.fill" : "heart") }
                .accessibilityLabel(L("В избранное", "Сараланганларга"))
            Menu {
                ShareLink(item: Links.listing(item.id)) { Label(L("Поделиться", "Улашиш"), systemImage: "square.and.arrow.up") }
                Button { openURL(Links.report(item.id)) } label: { Label(L("Пожаловаться", "Шикоят қилиш"), systemImage: "flag") }
                Button(role: .destructive) { store.hide(item.id); dismiss() } label: { Label(L("Скрыть объявление", "Эълонни яшириш"), systemImage: "eye.slash") }
            } label: { Image(systemName: "ellipsis") }.accessibilityLabel(L("Действия", "Амаллар"))
        }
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
