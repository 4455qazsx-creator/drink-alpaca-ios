import SwiftUI

// MARK: - 插画羊驼 + 身体分层水量
// 主形象是一张透明底插画，喝水量以"身体内的彩色分层液体"叠加显示。
// 动画：待机呼吸/摇摆/偶尔小跳 + 身边气泡上浮，喝水弹跳，点它晃一晃，达标连跳。

struct LlamaView: View {
    let entries: [DrinkEntry]
    let goal: Int
    var lastDrinkAt: Date? = nil
    var lastGoalAt: Date? = nil
    var pokeAt: Date? = nil
    var skin: SkinDef = SkinDef.all[0]
    @State private var displayedFrac: CGFloat = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            GeometryReader { geo in
                let s = geo.size
                let total = entries.reduce(0) { $0 + $1.ml }
                let frac = min(1, CGFloat(total) / CGFloat(max(goal, 1)))
                let achieved = total >= goal

                ZStack {
                    // 分层液体（插画背面 + 插画半透明遮罩之间）
                    liquidLayer(frac: displayedFrac, achieved: achieved, now: timeline.date)
                        .frame(width: s.width, height: s.height)
                        .mask(ArtworkImage(name: "llama"))

                    // 插画本体
                    ArtworkImage(name: "llama")
                        .opacity(0.92)
                        .blendMode(.multiply)

                    // 身边上浮的小气泡，让画面活起来
                    bubbles(now: timeline.date, size: s)
                }
                .frame(width: s.width, height: s.height)
                .modifier(LlamaMotion(lastDrinkAt: lastDrinkAt, lastGoalAt: lastGoalAt, pokeAt: pokeAt, now: timeline.date))
                .onAppear {
                    // 进 App 时水位从 0 涨到当前进度，像刚倒进去一样
                    withAnimation(.spring(response: 0.9, dampingFraction: 0.8)) {
                        displayedFrac = frac
                    }
                }
                .onChange(of: total) { _ in
                    // 喝一杯后水位用弹簧涨上去，而不是瞬间跳变
                    withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) {
                        displayedFrac = frac
                    }
                }
            }
        }
    }

    // MARK: 气泡

    private func bubbles(now: Date, size: CGSize) -> some View {
        let t = now.timeIntervalSinceReferenceDate
        return ZStack {
            ForEach(0..<9, id: \.self) { i in
                let seed = Double(i)
                let phase = (t / 4.5 + seed * 0.37).truncatingRemainder(dividingBy: 1)
                let xRatio = 0.16 + 0.68 * (seed * 0.618).truncatingRemainder(dividingBy: 1)
                let x = size.width * CGFloat(xRatio) + CGFloat(sin(t * 1.3 + seed * 1.7) * 6)
                let y = size.height * CGFloat(0.94 - 0.80 * phase)
                let d = CGFloat(8 + (i % 3) * 6)
                Circle()
                    .fill(Color.white.opacity(0.16 * (1 - phase)))
                    .overlay(
                        Circle().stroke(Color(hex: 0x7FD3F5).opacity(0.55 * (1 - phase)), lineWidth: 1.5)
                    )
                    .frame(width: d, height: d)
                    .position(x: x, y: y)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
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

// MARK: - 羊驼动作
// 待机：呼吸起伏（纵向拉伸比横向大，像毛茸茸的身体在喘气）+ 左右摇摆 + 每 7 秒小跳一下
// 喝水：大弹跳 + 晃头；点它：小跳 + 扭一扭；达标：连跳摇摆

struct LlamaMotion: ViewModifier {
    var lastDrinkAt: Date?
    var lastGoalAt: Date?
    var pokeAt: Date?
    var now: Date

    func body(content: Content) -> some View {
        let t = now.timeIntervalSinceReferenceDate
        let breath = sin(t * 1.9)
        var scaleX: CGFloat = 1 + CGFloat(breath) * 0.012
        var scaleY: CGFloat = 1 + CGFloat(breath) * 0.020
        var bounce: CGFloat = CGFloat(sin(t * 1.9) * 3)
        var tilt: Double = sin(t * 0.9) * 1.8

        // 待机小跳：每 7 秒跳一次，起跳时身体拉长、落地回弹
        let cycle = t.truncatingRemainder(dividingBy: 7)
        if cycle < 0.75 {
            let p = cycle / 0.75
            let hop = sin(p * Double.pi)
            bounce += CGFloat(hop) * 16
            scaleY += CGFloat(hop) * 0.030
            scaleX -= CGFloat(hop) * 0.015
            tilt += sin(p * Double.pi * 2) * 1.5
        }

        if let d = lastDrinkAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 1.0 {
                let hop = sin(e / 1.0 * Double.pi)
                bounce += CGFloat(hop) * 24
                scaleY += CGFloat(hop) * 0.040
                scaleX -= CGFloat(hop) * 0.020
                tilt += sin(e / 1.0 * Double.pi * 3) * 3
            }
        }
        if let d = lastGoalAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 1.8 {
                bounce += CGFloat(abs(sin(e / 1.8 * Double.pi * 2))) * 26
                tilt += sin(e / 1.8 * Double.pi * 4) * 4
            }
        }
        if let d = pokeAt {
            let e = now.timeIntervalSince(d)
            if e >= 0 && e < 0.7 {
                bounce += CGFloat(sin(e / 0.7 * Double.pi)) * 10
                tilt += sin(e / 0.7 * Double.pi * 3) * 6
            }
        }

        return content
            .scaleEffect(x: scaleX, y: scaleY, anchor: .bottom)
            .rotationEffect(.degrees(tilt), anchor: .bottom)
            .offset(y: -bounce)
    }
}
