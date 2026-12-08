import Foundation

/// Локальный TL-патчер (без каких-либо сетевых запросов).
/// Отвечает за локальную подмену баланса Stars / GRAM в TL-ответах
/// и локальное списание средств при отправке визуальных подарков и NFT.
@objc(TLWirePatcher)
public final class TLWirePatcher: NSObject {
    // Известные TL-конструкторы (слой 190+ / Telegram 13.x)
    private static let starsStatusConstructor: UInt32 = 0x6c9ce81d
    private static let starsAmountConstructor: UInt32 = 0xbbb6b4a3
    private static let starsTonAmountConstructor: UInt32 = 0x74aee3e0

    /// Вызывается при получении TL-ответа с балансом Stars (`payments.starsStatus`).
    /// Подменяет поле `balance` на значение из `LocalStore.shared.starsBalance`.
    @objc public static func patchStarsStatusPayload(_ data: Data) -> Data {
        guard data.count >= 12 else { return data }
        let ctor = data.withUnsafeBytes { $0.load(fromByteOffset: 0, as: UInt32.self) }
        guard ctor == starsStatusConstructor else { return data }

        var mutable = data
        // flags (4) + starsAmount ctor (4) + amount (Int64, 8)
        if mutable.count >= 16 {
            let subCtor = mutable.withUnsafeBytes { $0.load(fromByteOffset: 8, as: UInt32.self) }
            if subCtor == starsAmountConstructor || subCtor == starsTonAmountConstructor {
                var newBalance = LocalStore.shared.starsBalance
                mutable.replaceSubrange(12..<20, with: Data(bytes: &newBalance, count: 8))
            }
        }
        return mutable
    }

    /// Локальная обработка отправки подарка / NFT:
    /// списывает баланс Stars/GRAM и сохраняет подарок в `LocalStore`.
    @objc public static func handleLocalGiftSend(
        peerId: Int64,
        giftId: Int64,
        title: String,
        starsCost: Int64,
        gramCostNano: Int64,
        isNFT: Bool
    ) -> Bool {
        let record = LocalGiftRecord(
            peerId: peerId,
            giftId: giftId,
            title: title,
            starsCost: starsCost,
            gramCostNano: gramCostNano,
            isNFT: isNFT
        )
        return LocalStore.shared.addGift(record)
    }
}
