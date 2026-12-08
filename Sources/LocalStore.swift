import Foundation

public struct LocalGiftRecord: Codable, Equatable {
    public let id: UInt64
    public let peerId: Int64
    public let giftId: Int64
    public let title: String
    public let starsCost: Int64
    public let gramCostNano: Int64
    public let isNFT: Bool
    public let nftSlug: String?
    public let message: String?
    public let date: Int32

    public init(
        id: UInt64 = UInt64.random(in: 1...UInt64.max),
        peerId: Int64,
        giftId: Int64,
        title: String,
        starsCost: Int64,
        gramCostNano: Int64 = 0,
        isNFT: Bool = false,
        nftSlug: String? = nil,
        message: String? = nil,
        date: Int32 = Int32(Date().timeIntervalSince1970)
    ) {
        self.id = id
        self.peerId = peerId
        self.giftId = giftId
        self.title = title
        self.starsCost = starsCost
        self.gramCostNano = gramCostNano
        self.isNFT = isNFT
        self.nftSlug = nftSlug
        self.message = message
        self.date = date
    }
}

public final class LocalStore {
    public static let shared = LocalStore()

    private let defaults = UserDefaults.standard
    private let queue = DispatchQueue(label: "localgram.store.queue", attributes: .concurrent)

    private enum Keys {
        static let starsBalance = "localgram_stars_balance"
        static let gramBalanceNano = "localgram_gram_balance_nano"
        static let giftsFile = "local_gifts.json"
        static let initialized = "localgram_initialized"
        static let autoDeduct = "localgram_auto_deduct"
    }

    private var giftsURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("LocalGram", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent(Keys.giftsFile)
    }

    private init() {
        if !defaults.bool(forKey: Keys.initialized) {
            defaults.set(true, forKey: Keys.initialized)
            defaults.set(Int64(10000), forKey: Keys.starsBalance)
            defaults.set(Int64(500_000_000_000), forKey: Keys.gramBalanceNano) // 500 GRAM
            defaults.set(true, forKey: Keys.autoDeduct)
        }
    }

    // MARK: - Balances

    public var starsBalance: Int64 {
        get {
            queue.sync {
                Int64(defaults.integer(forKey: Keys.starsBalance))
            }
        }
        set {
            queue.async(flags: .barrier) {
                self.defaults.set(max(0, newValue), forKey: Keys.starsBalance)
                self.notifyUpdated()
            }
        }
    }

    public var gramBalanceNano: Int64 {
        get {
            queue.sync {
                (defaults.object(forKey: Keys.gramBalanceNano) as? NSNumber)?.int64Value ?? 0
            }
        }
        set {
            queue.async(flags: .barrier) {
                self.defaults.set(max(0, newValue), forKey: Keys.gramBalanceNano)
                self.notifyUpdated()
            }
        }
    }

    public var autoDeductOnSend: Bool {
        get { defaults.bool(forKey: Keys.autoDeduct) }
        set { defaults.set(newValue, forKey: Keys.autoDeduct) }
    }

    public func adjustStars(by delta: Int64) {
        starsBalance = max(0, starsBalance + delta)
    }

    public func adjustGram(byNano delta: Int64) {
        gramBalanceNano = max(0, gramBalanceNano + delta)
    }

    @discardableResult
    public func spendStars(_ amount: Int64) -> Bool {
        guard amount >= 0 else { return false }
        if !autoDeductOnSend { return true }
        let current = starsBalance
        guard current >= amount else { return false }
        starsBalance = current - amount
        return true
    }

    @discardableResult
    public func spendGram(nano amount: Int64) -> Bool {
        guard amount >= 0 else { return false }
        if !autoDeductOnSend { return true }
        let current = gramBalanceNano
        guard current >= amount else { return false }
        gramBalanceNano = current - amount
        return true
    }

    // MARK: - Gifts & NFTs

    public func allGifts() -> [LocalGiftRecord] {
        queue.sync {
            guard let data = try? Data(contentsOf: giftsURL),
                  let items = try? JSONDecoder().decode([LocalGiftRecord].self, from: data) else {
                return []
            }
            return items.sorted { $0.date > $1.date }
        }
    }

    public func gifts(forPeer peerId: Int64) -> [LocalGiftRecord] {
        allGifts().filter { $0.peerId == peerId }
    }

    public func addGift(_ gift: LocalGiftRecord) -> Bool {
        if gift.starsCost > 0 && !spendStars(gift.starsCost) {
            return false
        }
        if gift.gramCostNano > 0 && !spendGram(nano: gift.gramCostNano) {
            return false
        }
        queue.async(flags: .barrier) {
            var current = (try? Data(contentsOf: self.giftsURL)).flatMap {
                try? JSONDecoder().decode([LocalGiftRecord].self, from: $0)
            } ?? []
            current.insert(gift, at: 0)
            if let encoded = try? JSONEncoder().encode(current) {
                try? encoded.write(to: self.giftsURL, options: .atomic)
            }
            self.notifyUpdated()
        }
        return true
    }

    public func removeGift(id: UInt64) {
        queue.async(flags: .barrier) {
            var current = (try? Data(contentsOf: self.giftsURL)).flatMap {
                try? JSONDecoder().decode([LocalGiftRecord].self, from: $0)
            } ?? []
            current.removeAll { $0.id == id }
            if let encoded = try? JSONEncoder().encode(current) {
                try? encoded.write(to: self.giftsURL, options: .atomic)
            }
            self.notifyUpdated()
        }
    }

    public func resetAll() {
        queue.async(flags: .barrier) {
            self.defaults.set(Int64(10000), forKey: Keys.starsBalance)
            self.defaults.set(Int64(500_000_000_000), forKey: Keys.gramBalanceNano)
            try? FileManager.default.removeItem(at: self.giftsURL)
            self.notifyUpdated()
        }
    }

    private func notifyUpdated() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Notification.Name("LocalGramStoreDidUpdate"), object: nil)
        }
    }
}
