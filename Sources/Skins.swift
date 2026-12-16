import SwiftUI

// MARK: - 羊驼皮肤（里程碑解锁）

struct SkinDef: Identifiable, Equatable {
    enum Unlock: Equatable {
        case always
        case streak(Int)
        case drinks(Int)
        case variety(Int)
    }

    let id: String
    let name: String
    let bodyHex: UInt32
    let faceHex: UInt32
    let legHex: UInt32
    let unlockText: String
    let unlock: Unlock

    var bodyColor: Color { Color(hex: bodyHex) }
    var faceColor: Color { Color(hex: faceHex) }
    var legColor: Color { Color(hex: legHex) }

    static let all: [SkinDef] = [
        SkinDef(id: "default", name: "奶白羊驼", bodyHex: 0xF3EEE9, faceHex: 0xE8C9A6,
                legHex: 0x5A4636, unlockText: "默认形象", unlock: .always),
        SkinDef(id: "matcha", name: "抹茶羊驼", bodyHex: 0xDDE9CF, faceHex: 0xCDB89A,
                legHex: 0x5A4636, unlockText: "连续打卡 3 天", unlock: .streak(3)),
        SkinDef(id: "peach", name: "蜜桃羊驼", bodyHex: 0xFBE0D5, faceHex: 0xEBC4A8,
                legHex: 0x5A4636, unlockText: "累计喝 50 杯", unlock: .drinks(50)),
        SkinDef(id: "ocean", name: "海盐羊驼", bodyHex: 0xD7E6F2, faceHex: 0xC4A98C,
                legHex: 0x5A4636, unlockText: "喝到 6 种饮品", unlock: .variety(6))
    ]

    func isUnlocked(streak: Int, totalDrinks: Int, variety: Int) -> Bool {
        switch unlock {
        case .always: return true
        case .streak(let n): return streak >= n
        case .drinks(let n): return totalDrinks >= n
        case .variety(let n): return variety >= n
        }
    }
}
