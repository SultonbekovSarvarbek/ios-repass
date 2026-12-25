import AuthenticationServices
import SwiftUI

struct LoginView: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    @State private var waitingCode = false
    @State private var code = ""
    @State private var busy = false
    @State private var problem: String?
    @State private var nonce = Account.nonce()
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if waitingCode { codeStep } else { choice }
                    if let problem { Text(problem).font(.subheadline).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
                }.padding(20)
            }
            .background(Color.page)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Закрыть", "Ёпиш")) { dismiss() } } }
            .disabled(busy).overlay { if busy { ProgressView().controlSize(.large) } }
        }
        .onAppear { useLink() }
        .onChange(of: account.linkCode) { useLink() }
        .onChange(of: account.signedIn) { if account.signedIn { dismiss() } }
    }

    @ViewBuilder private var choice: some View {
        Text(L("Войдите, чтобы договориться о цене", "Нархни келишиш учун киринг")).font(.display(.title2)).fixedSize(horizontal: false, vertical: true)
        Text(L("Предлагайте цену, смотрите контакты продавца и получайте уведомления об ответе.", "Нарх таклиф қилинг, сотувчи контактларини кўринг ва жавоб ҳақида билдиришнома олинг.")).foregroundStyle(Color.hint)
        Button { run { openURL(try await account.startTelegram()); waitingCode = true } } label: {
            Label(L("Войти через Telegram", "Telegram орқали кириш"), systemImage: "paperplane.fill")
        }.buttonStyle(MainButton()).padding(.top, 10)
        SignInWithAppleButton(.signIn) { request in
            nonce = Account.nonce()
            request.requestedScopes = [.fullName]
            request.nonce = Account.sha256(nonce)
        } onCompletion: { result in
            switch result {
            case .success(let auth):
                guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return }
                run { try await account.apple(credential, nonce: nonce) }
            case .failure(let error):
                if (error as? ASAuthorizationError)?.code != .canceled { problem = L("Не получилось войти через Apple. Попробуйте ещё раз.", "Apple орқали кириб бўлмади. Қайта уриниб кўринг.") }
            }
        }
        .signInWithAppleButtonStyle(scheme == .dark ? .white : .black).frame(height: 52).clipShape(.capsule)
        Text(L("Уже пользуетесь ботом Repass? Входите через Telegram: ваши объявления и сделки будут здесь.", "Repass ботидан фойдаланасизми? Telegram орқали киринг: эълон ва битимларингиз шу ерда бўлади."))
            .font(.footnote).foregroundStyle(Color.hint)
        Text(.init(L("Входя, вы принимаете [соглашение](\(Links.terms)) и [политику конфиденциальности](\(Links.privacy)).", "Кириш билан [келишув](\(Links.terms)) ва [махфийлик сиёсати](\(Links.privacy))ни қабул қиласиз.")))
            .font(.footnote).foregroundStyle(Color.hint)
    }

    @ViewBuilder private var codeStep: some View {
        Text(L("Введите код из Telegram", "Telegram'даги кодни киритинг")).font(.display(.title2))
        Text(L("Нажмите «Старт» в боте Repass. Он пришлёт код и кнопку для возврата сюда.", "Repass ботида «Старт»ни босинг. У код ва бу ерга қайтиш тугмасини юборади.")).foregroundStyle(Color.hint)
        TextField("000000", text: $code)
            .font(.system(size: 32, weight: .bold).monospacedDigit()).multilineTextAlignment(.center)
            .keyboardType(.numberPad).textContentType(.oneTimeCode).focused($typing)
            .padding(16).background(Color.surface, in: .rect(cornerRadius: 20))
            .accessibilityLabel(L("Код из Telegram", "Telegram'даги код"))
            .onChange(of: code) {
                let digits = String(code.filter(\.isNumber).prefix(6))
                if digits != code { code = digits }
                if digits.count == 6 { finish() }
            }
        Button(L("Войти", "Кириш")) { finish() }.buttonStyle(MainButton()).disabled(code.count != 6).opacity(code.count == 6 ? 1 : 0.4)
        Button(L("Открыть бота ещё раз", "Ботни яна очиш")) { run { openURL(try await account.startTelegram()); code = "" } }.frame(maxWidth: .infinity).padding(8)
        Button(L("Войти другим способом", "Бошқа усулда кириш")) { waitingCode = false; problem = nil }.frame(maxWidth: .infinity).padding(8)
    }

    private func useLink() {
        guard let link = account.linkCode else { return }
        waitingCode = true
        account.linkCode = nil
        code = link
        finish() // the field is only appearing now, its onChange does not see this
    }
    private func finish() {
        guard code.count == 6, !busy else { return }
        typing = false
        run { try await account.finishTelegram(code: code) }
    }
    private func run(_ work: @escaping () async throws -> Void) {
        busy = true; problem = nil
        Task { do { try await work() } catch { if !(error is CancellationError) { problem = error.localizedDescription } }; busy = false }
    }
}

/// A place for those who are not signed in yet.
struct NeedLogin: View {
    let title: String, icon: String, text: String
    @Environment(Account.self) private var account
    var body: some View {
        ContentUnavailableView { Label(title, systemImage: icon) } description: { Text(text) } actions: {
            Button(L("Войти", "Кириш")) { account.askLogin = true }.buttonStyle(MainButton())
        }
    }
}
