#if DEBUG
import SwiftUI
import TKUIKit

/// Скрытый экран тестовых функций (только DEBUG).
struct TestModeScreen: View {
    @ObservedObject var store: TestWalletStore

    @State private var exactBalanceText = ""
    @State private var nftCollection = ""
    @State private var nftName = ""
    @State private var nftTokenId = ""
    @State private var isAddNFTFormShown = false
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section(footer: Text("Шапка баланса показывает данные из локального хранилища, пока режим включён.")) {
                Toggle("Тестовый режим", isOn: Binding(
                    get: { store.isEnabled },
                    set: { store.setEnabled($0) }
                ))
                row("Баланс", "\(TestWalletStore.format(store.data.balance)) TON")
                row("NFT", "\(store.data.nfts.count)")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Адрес").foregroundStyle(.textSecondary)
                    Text(store.data.address)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                }
                if store.isLoading {
                    HStack { ProgressView(); Text("Загрузка…") }
                }
            }

            Section("Баланс") {
                action("➕ Добавить 100 TON") { try await store.addBalance(100) }
                action("➖ Списать 10 TON") { try await store.subtractBalance(10) }
                HStack {
                    TextField("Например, 12,5", text: $exactBalanceText)
                        .keyboardType(.decimalPad)
                    Button("Установить") {
                        guard let value = Self.parseDecimal(exactBalanceText) else {
                            errorMessage = TestWalletStore.StoreError.invalidAmount.localizedDescription
                            return
                        }
                        run { try await store.setExactBalance(value) }
                    }
                }
            }

            Section("NFT") {
                action("🖼 Сгенерировать 5 случайных NFT") { await store.generateRandomNFTs(count: 5) }
                Button("🖼 Добавить NFT вручную") { isAddNFTFormShown.toggle() }
                if isAddNFTFormShown {
                    TextField("Коллекция", text: $nftCollection)
                    TextField("Название", text: $nftName)
                    TextField("Token ID", text: $nftTokenId)
                    Button("Сохранить NFT") {
                        let nft = TestNFT(
                            collectionName: nftCollection.isEmpty ? "Manual" : nftCollection,
                            nftName: nftName.isEmpty ? "Untitled" : nftName,
                            tokenId: nftTokenId.isEmpty ? UUID().uuidString : nftTokenId,
                            imageURL: nil
                        )
                        run { await store.addNFT(nft) }
                        nftCollection = ""; nftName = ""; nftTokenId = ""
                        isAddNFTFormShown = false
                    }
                }
                action("🗑 Удалить все NFT", role: .destructive) { await store.removeAllNFTs() }
                ForEach(store.data.nfts) { nft in
                    VStack(alignment: .leading) {
                        Text(nft.nftName)
                        Text("\(nft.collectionName) · \(nft.tokenId)")
                            .font(.caption)
                            .foregroundStyle(.textSecondary)
                    }
                    .swipeActions {
                        Button("Удалить", role: .destructive) {
                            run { await store.removeNFT(id: nft.tokenId) }
                        }
                    }
                }
            }

            Section("Кошелёк") {
                action("🆕 Сгенерировать новый тестовый адрес") { await store.regenerateAddress() }
                action("♻️ Сбросить кошелёк", role: .destructive) { await store.resetWallet() }
            }

            if !store.data.transactions.isEmpty {
                Section("История") {
                    ForEach(store.data.transactions.prefix(20)) { tx in
                        row(tx.comment ?? tx.type.rawValue, TestWalletStore.format(tx.amount))
                    }
                }
            }
        }
        .disabled(store.isLoading)
        .alert("Ошибка", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.textSecondary)
        }
    }

    private func action(
        _ title: String,
        role: ButtonRole? = nil,
        _ work: @escaping @MainActor () async throws -> Void
    ) -> some View {
        Button(title, role: role) { run(work) }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        Task { @MainActor in
            do {
                try await work()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Принимает и запятую, и точку как десятичный разделитель.
    static func parseDecimal(_ text: String) -> Decimal? {
        let normalized = text
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard !normalized.isEmpty else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }
}

/// Контроллер-обёртка: весь хостинг SwiftUI идёт через TKHostingController.
final class TestModeViewController: TKHostingController<TestModeScreen> {
    init() {
        super.init(content: TestModeScreen(store: .shared))
        title = "Тестовые функции"
    }
}
#endif
