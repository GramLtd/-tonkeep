#if DEBUG
import Foundation

/// Локальное хранилище тестового кошелька (JSON в Documents).
/// Только для DEBUG-сборок: без сети, без ключей, без реальных адресов.
@MainActor
final class TestWalletStore: ObservableObject {
    enum StoreError: LocalizedError {
        case insufficientFunds
        case invalidAmount

        var errorDescription: String? {
            switch self {
            case .insufficientFunds: return "Недостаточно средств"
            case .invalidAmount: return "Некорректная сумма"
            }
        }
    }

    static let shared = TestWalletStore()

    /// Рассылается после каждого изменения, чтобы UI вне SwiftUI (например, шапка баланса) обновился.
    static let didChangeNotification = Notification.Name("TestWalletStore.didChange")

    @Published private(set) var data: TestWalletData
    @Published private(set) var isLoading = false

    /// Имитация сетевой задержки; параметр, чтобы тесты могли передать 0.
    private let simulatedDelay: UInt64
    private let fileURL: URL

    init(
        fileURL: URL = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("test_wallet.json"),
        simulatedDelayNanoseconds: UInt64 = 300_000_000
    ) {
        self.fileURL = fileURL
        self.simulatedDelay = simulatedDelayNanoseconds
        if let raw = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(TestWalletData.self, from: raw) {
            data = decoded
        } else {
            data = .empty(address: TestAddressGenerator.make())
        }
    }

    var isEnabled: Bool { data.isEnabled }

    // MARK: - Режим

    func setEnabled(_ enabled: Bool) {
        data.isEnabled = enabled
        persist()
    }

    // MARK: - Баланс

    func addBalance(_ amount: Decimal) async throws {
        let value = Self.rounded(amount)
        guard value > 0 else { throw StoreError.invalidAmount }
        await simulateLoading()
        data.balance = Self.rounded(data.balance + value)
        record(.deposit, amount: value, comment: "Тестовое пополнение")
    }

    func subtractBalance(_ amount: Decimal) async throws {
        let value = Self.rounded(amount)
        guard value > 0 else { throw StoreError.invalidAmount }
        // Проверяем до задержки и повторно после: состояние могло измениться за время ожидания.
        guard data.balance >= value else { throw StoreError.insufficientFunds }
        await simulateLoading()
        guard data.balance >= value else { throw StoreError.insufficientFunds }
        data.balance = Self.rounded(data.balance - value)
        record(.withdraw, amount: value, comment: "Тестовое списание")
    }

    func setExactBalance(_ amount: Decimal) async throws {
        let value = Self.rounded(amount)
        guard value >= 0 else { throw StoreError.invalidAmount }
        await simulateLoading()
        data.balance = value
        record(.setBalance, amount: value, comment: "Установлен точный баланс")
    }

    // MARK: - NFT

    func addNFT(_ nft: TestNFT) async {
        await simulateLoading()
        data.nfts.removeAll { $0.tokenId == nft.tokenId }
        data.nfts.append(nft)
        persist()
    }

    func removeNFT(id: String) async {
        await simulateLoading()
        data.nfts.removeAll { $0.tokenId == id }
        persist()
    }

    func removeAllNFTs() async {
        await simulateLoading()
        data.nfts.removeAll()
        persist()
    }

    func generateRandomNFTs(count: Int) async {
        await simulateLoading()
        let collections = ["Test Punks", "Debug Diamonds", "Local Cats", "Mock Usernames"]
        for _ in 0 ..< max(0, count) {
            let tokenId = String(UUID().uuidString.prefix(8)).lowercased()
            let collection = collections.randomElement() ?? "Test"
            data.nfts.append(
                TestNFT(
                    collectionName: collection,
                    nftName: "\(collection) #\(Int.random(in: 1 ... 9999))",
                    tokenId: tokenId,
                    // Плейсхолдер-изображение; загружается только если UI его покажет.
                    imageURL: URL(string: "https://picsum.photos/seed/\(tokenId)/300")
                )
            )
        }
        persist()
    }

    // MARK: - Кошелёк

    func resetWallet() async {
        await simulateLoading()
        data.balance = 0
        data.nfts = []
        record(.reset, amount: 0, comment: "Сброс кошелька")
    }

    func regenerateAddress() async {
        await simulateLoading()
        data.address = TestAddressGenerator.make()
        persist()
    }

    // MARK: - Внутреннее

    private func simulateLoading() async {
        isLoading = true
        defer { isLoading = false }
        try? await Task.sleep(nanoseconds: simulatedDelay)
    }

    private func record(_ type: TestTransaction.Kind, amount: Decimal, comment: String?) {
        data.transactions.insert(
            TestTransaction(id: UUID(), type: type, amount: amount, date: Date(), comment: comment),
            at: 0
        )
        persist()
    }

    private func persist() {
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: fileURL, options: .atomic)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    /// Все суммы округляются до 4 знаков.
    static func rounded(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 4, .plain)
        return result
    }

    static func format(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4
        formatter.groupingSeparator = " "
        formatter.decimalSeparator = ","
        return formatter.string(from: rounded(value) as NSDecimalNumber) ?? "\(value)"
    }
}

/// Генератор псевдо-адресов: "UQ" + 48 символов base64url. Не является валидным адресом TON.
enum TestAddressGenerator {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    static func make() -> String {
        "UQ" + String((0 ..< 48).map { _ in alphabet.randomElement()! })
    }
}
#endif
