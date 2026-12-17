import SwiftUI

// MARK: - 插画羊驼 + 身体分层水量
// 主形象是一张透明底插画，喝水量以"身体内的彩色分层液体"叠加显示。

struct LlamaView: View {
    let entries: [DrinkEntry]
    let goal: Int
    var lastDrinkAt: Date? = nil
    var lastGoalAt: Date? = nil
    var pokeAt: Date? = nil
    var skin: SkinDef = SkinDef.all[0]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            GeometryReader { geo in
                let s = geo.size
                let total = entries.reduce(0) { $0 + $1.ml }
                let frac = min(1, CGFloat(total) / CGFloat(max(goal, 1)))
                let achieved = total >= goal

                ZStack {
                    // 分层液体（插画背面 + 插画半透明遮罩之间）
                    liquidLayer(frac: frac, achieved: achieved, now: timeline.date)
                        .frame(width: s.width, height: s.height)
                        .mask(Image("llama").resizable().aspectRatio(contentMode: .fit))

                    // 插画本体
                    Image("llama")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .opacity(0.92)
                        .blendMode(.multiply)
                }
                .frame(width: s.width, height: s.height)
                .modifier(LlamaMotion(lastDrinkAt: lastDrinkAt, lastGoalAt: lastGoalAt, pokeAt: pokeAt, now: timeline.date))
            }
        }
    }

    private func liquidLayer(frac: CGFloat, achieved: Bool, now: Date) -> some View {
        let colors: [Color] = entries.isEmpty ? [Color(hex: 0x7FD3F5)] : entries.map { DrinkCatalog.type($0.drinkId).color }
        return GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            let level = h * (1 - frac)
            let t = now.timeIntervalSinceReferenceDate
            ZStack(alignment: .bottom) {
                // 背景浅底
                Color(hex: 0xEAF6FF)

                // 分层色带
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, e in
                        let hh = h * (CGFloat(e.ml) / CGFloat(max(goal, 1)))
                        DrinkCatalog.type(e.drinkId).color
                            .frame(height: max(hh, 0))
                    }
                    if entries.isEmpty {
                        Color(hex: 0x7FD3F5)
                    }
                }
                .frame(width: w, height: h * frac, alignment: .bottom)
                .clipped()

                // 波浪液面
                WaveShape(phase: t * 1.6, amp: 5, frac: frac)
                    .fill(Color.white.opacity(0.35))
                    .frame(height: 14)
                    .offset(y: level - 7)
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - 波浪形

struct WaveShape: Shape {
    var phase: Double
    var amp: CGFloat
    var frac: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let mid = rect.midY
        p.move(to: CGPoint(x: 0, y: mid))
        var x: CGFloat = 0
        while x <= w {
            let y = mid + amp * sin(x / 30 + phase)
            p.addLine(to: CGPoint(x: x, y: y))
            x += 3
        }
        p.addLine(to: CGPoint(x: w, y: rect.maxY))
        p.addLine(to: CGPoint(x: 0, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 羊驼动作（呼吸 / 喝一口弹跳 / 达成摇摆）

struct LlamaMotion: ViewModifier {
    var lastDrinkAt: Date?
    var lastGoalAt: Date?
    var pokeAt: Date?
    var now: Date

    func body(content: Content) -> some View {
        let t = now.timeIntervalSinceReferenceDate
        var bounce: CGFloat = 0
        var tilt: Double = sin(t * 0.6) * 0.6
        if let d = lastDrinkAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 0.9 {
                bounce += sin(e / 0.9 * .pi) * 10
            }
        }
        if let d = lastGoalAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 1.6 {
                bounce += abs(sin(e / 1.6 * .pi * 2)) * 14
                tilt += sin(e / 1.6 * .pi * 4) * 2.5
            }
        }
        if let d = pokeAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 0.6 {
                tilt += sin(e / 0.6 * .pi * 3) * 4
            }
        }
        let breath = 1 + sin(t * 1.7) * 0.008

        return content
            .scaleEffect(x: breath, y: breath)
            .rotationEffect(.degrees(tilt))
            .offset(y: -bounce)
    }
}
