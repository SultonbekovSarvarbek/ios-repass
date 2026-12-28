import SwiftUI

struct PassesView: View {
    @Environment(Passes.self) private var passes
    @Environment(Account.self) private var account
    @State private var editing: Pass?
    @State private var denied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    BrandBar { SellBanner(plus: true) }
                    PageTitle(L("Мои абонементы", "Абонементларим"))
                    SellBanner()
                    if account.me?.apple == false {
                        NavigationLink { MyListingsView() } label: {
                            HStack { Label(L("Мои объявления", "Эълонларим"), systemImage: "ticket"); Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.hint) }.card()
                        }.buttonStyle(.plain)
                    }
                    SectionTitle(L("Напоминания о сроке", "Муддат эслатмалари"))
                    if passes.items.isEmpty {
                        ContentUnavailableView {
                            Label(L("Следите за своим абонементом", "Абонементингизни кузатиб боринг"), systemImage: "calendar.badge.clock")
                        } description: {
                            Text(L("Добавьте даты: покажем, сколько осталось, и напомним за 30, 7 и 1 день до конца.", "Саналарни қўшинг: қанча қолганини кўрсатамиз ва тугашига 30, 7 ва 1 кун қолганда эслатамиз."))
                        } actions: {
                            Button(L("Указать даты", "Саналарни киритиш")) { editing = Pass() }.buttonStyle(MainButton())
                        }
                    }
                    ForEach(passes.items) { pass in Button { editing = pass } label: { PassCard(pass: pass) }.buttonStyle(.plain) }
                    if !passes.items.isEmpty { Button(L("Добавить напоминание", "Эслатма қўшиш")) { editing = Pass() }.font(.app(.headline)).padding(.vertical, 10) }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .mainPage()
            .sheet(item: $editing) { pass in
                PassForm(pass: pass, isNew: !passes.items.contains { $0.id == pass.id }) { saved in
                    Task { denied = !(await passes.save(saved)) }
                } onDelete: { passes.delete(pass) }
            }
            .alert(L("Уведомления выключены", "Билдиришномалар ўчирилган"), isPresented: $denied) { Button("OK") {} } message: {
                Text(L("Абонемент сохранён, но напомнить не сможем. Включите уведомления для Repass в настройках iPhone.", "Абонемент сақланди, лекин эслата олмаймиз. iPhone созламаларида Repass учун билдиришномаларни ёқинг."))
            }
        }
    }
}

struct PassCard: View {
    let pass: Pass
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { ClubTag(club: pass.club); Spacer(); if pass.remind { Image(systemName: "bell.fill").font(.app(.footnote)).foregroundStyle(Color.hint).accessibilityLabel(L("Напомним", "Эслатамиз")) } }
            if pass.daysLeft > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(pass.daysLeft)").font(.display(.largeTitle))
                    Text(L("дн. осталось", "кун қолди")).font(.app(.headline))
                }
            } else { Text(L("Срок закончился", "Муддати тугади")).font(.app(.headline)) }
            ProgressView(value: pass.used).tint(Color.lime).accessibilityHidden(true)
            Text(L("до \(Day.text(pass.end))", "\(Day.text(pass.end)) гача")).font(.app(.subheadline)).foregroundStyle(Color.hint)
        }.card().accessibilityElement(children: .combine)
    }
}

struct PassForm: View {
    @State var pass: Pass
    let isNew: Bool
    let onSave: (Pass) -> Void
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Picker(L("Клуб", "Клуб"), selection: $pass.club) { ForEach(Names.clubOrder, id: \.self) { Text(Names.club($0)).tag($0) } }
                DatePicker(L("Начало", "Бошланиши"), selection: $pass.start, displayedComponents: .date)
                DatePicker(L("Окончание", "Тугаши"), selection: $pass.end, in: pass.start..., displayedComponents: .date)
                Section { Toggle(L("Напомнить до окончания", "Тугашидан олдин эслатиш"), isOn: $pass.remind) } footer: {
                    Text(L("Это личное напоминание: другие его не видят, на продажу абонемент не выставляется. Данные хранятся только на этом iPhone.", "Бу шахсий эслатма: уни бошқалар кўрмайди, абонемент сотувга қўйилмайди. Маълумотлар фақат шу iPhone'да сақланади."))
                }
                if !isNew { Button(L("Удалить", "Ўчириш"), role: .destructive) { onDelete(); dismiss() } }
            }
            .navigationTitle(isNew ? L("Напоминание", "Эслатма") : L("Абонемент", "Абонемент")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Отмена", "Бекор қилиш")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("Сохранить", "Сақлаш")) { onSave(pass); dismiss() } }
            }
        }
    }
}
