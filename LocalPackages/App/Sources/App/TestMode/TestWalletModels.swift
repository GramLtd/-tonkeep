#if DEBUG
import Foundation

// Локальные модели тестового кошелька. Никак не связаны с KeeperCore и блокчейном.

struct TestNFT: Codable, Equatable, Identifiable {
    var id: String { tokenId }
    let collectionName: String
    let nftName: String
    let tokenId: String
    let imageURL: URL?
}

struct TestTransaction: Codable, Equatable, Identifiable {
    enum Kind: String, Codable {
        case deposit
        case withdraw
        case setBalance
        case reset
    }

    let id: UUID
    let type: Kind
    let amount: Decimal
    let date: Date
    let comment: String?
}

struct TestWalletData: Codable, Equatable {
    var isEnabled: Bool
    var address: String
    var balance: Decimal
    var nfts: [TestNFT]
    var transactions: [TestTransaction]

    static func empty(address: String) -> TestWalletData {
        TestWalletData(isEnabled: false, address: address, balance: 0, nfts: [], transactions: [])
    }
}
#endif
