import SwiftUI

struct PassesView: View {
    @Environment(Passes.self) private var passes
    @State private var editing: Pass?
    @State private var denied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if passes.items.isEmpty {
                        ContentUnavailableView {
                            Label(L("Следите за своим абонементом", "Абонементингизни кузатиб боринг"), systemImage: "calendar.badge.clock")
                        } description: {
                            Text(L("Добавьте даты: покажем, сколько осталось, и напомним за 30, 7 и 1 день до конца.", "Саналарни қўшинг: қанча қолганини кўрсатамиз ва тугашига 30, 7 ва 1 кун қолганда эслатамиз."))
                        } actions: {
                            Button(L("Добавить абонемент", "Абонемент қўшиш")) { editing = Pass() }.buttonStyle(MainButton())
                        }.padding(.top, 40)
                    }
                    ForEach(passes.items) { pass in Button { editing = pass } label: { PassCard(pass: pass) }.buttonStyle(.plain) }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle(L("Мои абонементы", "Абонементларим"))
            .toolbar { Button { editing = Pass() } label: { Image(systemName: "plus") }.accessibilityLabel(L("Добавить абонемент", "Абонемент қўшиш")) }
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
            HStack { ClubTag(club: pass.club); Spacer(); if pass.remind { Image(systemName: "bell.fill").font(.footnote).foregroundStyle(Color.hint).accessibilityLabel(L("Напомним", "Эслатамиз")) } }
            if pass.daysLeft > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(pass.daysLeft)").font(.display(.largeTitle))
                    Text(L("дн. осталось", "кун қолди")).font(.headline)
                }
            } else { Text(L("Срок закончился", "Муддати тугади")).font(.headline) }
            ProgressView(value: pass.used).tint(Color.lime).accessibilityHidden(true)
            Text(L("до \(Day.text(pass.end))", "\(Day.text(pass.end)) гача")).font(.subheadline).foregroundStyle(Color.hint)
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
                    Text(L("Данные хранятся только на этом iPhone.", "Маълумотлар фақат шу iPhone'да сақланади."))
                }
                if !isNew { Button(L("Удалить", "Ўчириш"), role: .destructive) { onDelete(); dismiss() } }
            }
            .navigationTitle(isNew ? L("Новый абонемент", "Янги абонемент") : L("Абонемент", "Абонемент")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Отмена", "Бекор қилиш")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("Сохранить", "Сақлаш")) { onSave(pass); dismiss() } }
            }
        }
    }
}
