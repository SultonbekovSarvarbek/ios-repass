import Foundation

struct Listing: Decodable, Identifiable, Hashable {
    struct Left: Decodable, Hashable { let n: Int; let unit: String }
    struct MonthCost: Decodable, Hashable { let fitTotal: Int?; let saving: Int?; let saved: Int? }
    struct Installment: Decodable, Hashable { let months: Int; let monthly: Int; let fee: Int?; let total: Int? }

    let id: Int
    let city: String
    let tariff: String?
    let endDate: String
    let price: Int
    let priceNegotiable: Bool
    let kind: String
    let club: String
    let verified: Bool
    let sold: Bool
    let freezeDays: Int?
    let left: Left?
    let monthCost: MonthCost?
    let installment: Installment?
    let bonusDays: Int?
    let vip: Bool?, top: Bool?
    let feeOnTop: Bool?
    let description: String?

    /// How it is paid, in the bot's words.
    var payment: String? {
        if let i = installment { return L("Рассрочка от \(money(i.monthly)) в мес.", "Бўлиб тўлаш: ойига \(money(i.monthly)) дан") }
        if feeOnTop == true { return isPromo ? nil : L("Полная оплата", "Тўлиқ тўлов") }
        return priceNegotiable ? L("Договорная цена", "Нарх келишилади") : L("Фиксированная цена", "Қатъий нарх")
    }

    var isPromo: Bool { kind == "promo" }
    var end: Date? { Day.parse(endDate) }
    var title: String {
        if isPromo, let tariff, !tariff.isEmpty { return tariff }
        guard let left else { return L("Абонемент", "Абонемент") }
        return left.unit == "m" ? L("Осталось \(left.n) мес.", "\(left.n) ой қолди") : L("Осталось \(left.n) дн.", "\(left.n) кун қолди")
    }
    /// What a month of use costs, for a membership with two months or more left.
    var perMonth: Int? {
        guard !isPromo, let end else { return nil }
        let months = Double(Day.left(to: end)) / 30.4375
        return months >= 2 ? Int((Double(price) / months / 1000).rounded()) * 1000 : nil
    }
}

struct Program: Decodable, Identifiable, Hashable {
    struct Price: Decodable, Hashable { let total: Int; let discount: Int }
    let code: String, name: String, desc: String, photo: String
    let kcal: Int, meals: Int, protein: Int, fat: Int, carbs: Int, perDay: Int
    let prices: [String: Price]
    var id: String { code }
}

struct Partner: Decodable, Identifiable, Hashable {
    struct Quote: Decodable, Hashable, Identifiable {
        let days: Int, total: Int, percent: Int, cashback: Int, giftDays: Int
        var id: Int { days }
        var perk: (icon: String, text: String) {
            if percent > 0 { return ("percent", L("Скидка \(percent)%", "\(percent)% чегирма")) }
            if cashback > 0 { return ("gift", L("Кэшбэк \(money(cashback))", "Кешбэк \(money(cashback))")) }
            if giftDays > 0 { return ("gift", L("+\(giftDays) день в подарок", "+\(giftDays) кун совға")) }
            return ("shippingbox", L("Доставка бесплатно", "Етказиш бепул"))
        }
    }
    struct Dish: Decodable, Hashable, Identifiable {
        let name: String, price: Int
        let kcal: Int?, kcalTo: Int?
        let quotes: [Quote]?
        var id: String { name }
        var energy: String? {
            guard let kcal, kcal > 0 else { return nil }
            return (kcalTo ?? 0) > kcal ? "\(money(kcal))–\(money(kcalTo!)) \(L("ккал", "ккал"))" : "\(money(kcal)) \(L("ккал", "ккал"))"
        }
    }
    struct Clip: Decodable, Hashable, Identifiable {
        let name: String, src: String, poster: String
        var id: String { src }
        var title: String { Self.titles[name].map { L($0.0, $0.1) } ?? L("Блюдо кухни", "Ошхона таоми") }
        private static let titles: [String: (String, String)] = [
            "syrniki": ("Сырники с малиновым джемом", "Малина жемли сирники"),
            "bowl": ("Боул с курицей, рисом и овощами", "Товуқ, гуруч ва сабзавотли боул"),
            "bulgur": ("Говядина с овощами и булгуром", "Сабзавот ва булғурли мол гўшти"),
            "curd": ("Творожная масса с ягодами и какао", "Резавор мева ва какаоли творог массаси"),
            "arugula": ("Салат с рукколой, морковью и печёным яблоком", "Руккола, сабзи ва пиширилган олмали салат"),
            "soup": ("Грибной крем-суп", "Қўзиқоринли крем-шўрва"),
            "beef": ("Говядина, запечённая с овощами", "Сабзавотлар билан пиширилган мол гўшти"),
            "egg": ("Овощной салат с яйцом", "Тухумли сабзавот салати"),
            "oatmeal": ("Овсянка с арахисовой пастой и бананом", "Ерёнғоқ пастаси ва бананли сули бўтқаси"),
            "chicken": ("Курица в сливочном соусе с цветной капустой", "Қаймоқли соусда гулкарамли товуқ"),
        ]
    }
    let id: Int
    let name: String, about: String
    let logo: String?, cover: String?
    let dishes: [String]
    let clips: [Clip]?
    let programs: [Dish]
}

struct FoodSale: Decodable, Identifiable, Hashable {
    let id: Int, days: Int, total: Int, off: Int
    let partnerName: String, program: String
    let end: String?, logo: String?
}

struct Catalog: Decodable { let items: [Listing]; let total: Int }
struct Nutrition: Decodable { let programs: [Program] }
struct Kitchens: Decodable { let partners: [Partner]; let sales: [FoodSale]; let sportfit: Bool }

enum Names {
    static let clubs = ["1fit": "1Fit", "ozone": "Ozone", "embassy": "Fitness Embassy", "ufc": "UFC Gym"]
    static let clubOrder = ["1fit", "ozone", "embassy", "ufc"]
    static func club(_ code: String) -> String { clubs[code] ?? code }
    private static let cities: [String: (String, String)] = [
        "tashkent": ("Ташкент", "Тошкент"),
        "samarkand": ("Самарканд", "Самарқанд"),
        "bukhara": ("Бухара", "Бухоро"),
        "andijan": ("Андижан", "Андижон"),
        "namangan": ("Наманган", "Наманган"),
        "fergana": ("Фергана", "Фарғона"),
        "nukus": ("Нукус", "Нукус"),
        "karshi": ("Карши", "Қарши"),
        "termez": ("Термез", "Термиз"),
        "jizzakh": ("Джизак", "Жиззах"),
        "gulistan": ("Гулистан", "Гулистон"),
        "navoi": ("Навои", "Навоий"),
        "urgench": ("Ургенч", "Урганч"),
        "nurafshon": ("Нурафшан", "Нурафшон"),
    ]
    static var cityCodes: [String] { cities.keys.sorted { city($0) < city($1) } }
    static func city(_ code: String) -> String { cities[code].map { L($0.0, $0.1) } ?? code }
}
