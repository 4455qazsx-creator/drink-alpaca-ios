import SwiftUI

// MARK: - 羊驼几何形状（300 x 340 坐标系，侧轮廓朝右）

enum LlamaGeom {
    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    static func capsule(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat, _ angleDeg: CGFloat = 0) -> Path {
        let r = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let p = Path(roundedRect: r, cornerRadius: min(w, h) / 2)
        var t = CGAffineTransform(translationX: cx, y: cy)
        t = t.rotated(by: angleDeg * .pi / 180)
        return p.applying(t)
    }

    static func rotated(_ p: Path, around base: CGPoint, deg: CGFloat) -> Path {
        let t = CGAffineTransform(translationX: base.x, y: base.y)
            .rotated(by: deg * .pi / 180)
            .translatedBy(x: -base.x, y: -base.y)
        return p.applying(t)
    }

    /// 四条细腿（含蹄子位置）
    static func legs() -> Path {
        var p = Path()
        p.addPath(capsule(92, 270, 17, 56))
        p.addPath(capsule(114, 270, 17, 56))
        p.addPath(capsule(174, 270, 17, 56))
        p.addPath(capsule(196, 270, 17, 56))
        return p
    }

    /// 蹄子
    static func hoof(_ cx: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: cx - 8.5, y: 292, width: 17, height: 14), cornerRadius: 6)
    }

    /// 身体：躯干 + 胸 + 臀 + 长脖 + 头 + 口鼻 + 尾
    static func body() -> Path {
        var p = Path()
        p.addPath(ellipse(130, 216, 86, 56))
        p.addPath(ellipse(178, 202, 44, 50))
        p.addPath(ellipse(88, 224, 46, 40))
        p.addPath(capsule(200, 140, 44, 110, 7))
        p.addPath(ellipse(224, 82, 33, 25))
        p.addPath(ellipse(246, 90, 19, 14))
        p.addPath(ellipse(44, 204, 17, 23))
        return p
    }

    static func tail() -> Path { ellipse(44, 204, 17, 23) }
    static func earLeft() -> Path { capsule(208, 44, 13, 38, -10) }
    static func earRight() -> Path { capsule(232, 42, 13, 38, 8) }
}

private func sn(_ x: CGFloat) -> CGFloat { CGFloat(sin(Double(x))) }
private func cs(_ x: CGFloat) -> CGFloat { CGFloat(cos(Double(x))) }
private func sn(_ x: Double) -> Double { sin(x) }
private func cs(_ x: Double) -> Double { cos(x) }

// MARK: - 会呼吸、眨眼、喝一口会蹦跶的羊驼

struct LlamaView: View {
    let entries: [DrinkEntry]
    let goal: Int
    var lastDrinkAt: Date? = nil
    var lastGoalAt: Date? = nil
    var pokeAt: Date? = nil
    var skin: SkinDef = SkinDef.all[0]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                draw(&context, size: size, now: timeline.date)
            }
        }
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, now: Date) {
        let t = now.timeIntervalSinceReferenceDate
        let s = min(size.width / 300.0, size.height / 340.0)
        guard s > 0 else { return }
        let ox = (size.width - 300 * s) / 2
        let oy = (size.height - 340 * s) / 2

        let total = entries.reduce(0) { $0 + $1.ml }
        let g = max(goal, 1)
        let achieved = total >= g
        let tf = CGFloat(t)

        // --- 动作参数 ---
        var bounce: CGFloat = 0
        var pop: CGFloat = 1
        var tiltDeg: CGFloat = sn(tf * 0.55) * 0.7
        if let d = lastDrinkAt {
            let e = CGFloat(now.timeIntervalSince(d))
            if e >= 0 && e < 0.9 {
                let p = e / 0.9
                bounce += sn(p * .pi) * 9
                pop += sn(p * .pi) * 0.03
            }
        }
        if let d = lastGoalAt {
            let e = CGFloat(now.timeIntervalSince(d))
            if e >= 0 && e < 1.6 {
                let p = e / 1.6
                bounce += abs(sn(p * .pi * 2)) * 14
                tiltDeg += sn(p * .pi * 4) * 2.5
            }
        }
        if let d = pokeAt {
            let e = CGFloat(now.timeIntervalSince(d))
            if e >= 0 && e < 0.6 {
                let p = e / 0.6
                tiltDeg += sn(p * .pi * 3) * 4
            }
        }
        let breath = sn(tf * 1.7) * 0.010

        ctx.translateBy(x: ox + 150 * s, y: oy + 335 * s)
        ctx.rotate(by: .degrees(Double(tiltDeg)))
        ctx.scaleBy(x: s * pop, y: s * pop * (1 + breath))
        ctx.translateBy(x: -150, y: -335)
        ctx.translateBy(x: 0, y: -bounce)

        // --- 耳朵、尾巴 ---
        let cycle = tf.truncatingRemainder(dividingBy: 5.3)
        let flick: CGFloat = cycle < 0.45 ? sn(cycle / 0.45 * .pi * 2) * 7 : 0
        let earL = LlamaGeom.rotated(LlamaGeom.earLeft(), around: CGPoint(x: 209, y: 58), deg: sn(tf * 1.3) * 2.5 + flick)
        let earR = LlamaGeom.rotated(LlamaGeom.earRight(), around: CGPoint(x: 231, y: 56), deg: sn(tf * 1.3 + 0.7) * 2.5 - flick)
        let tail = LlamaGeom.rotated(LlamaGeom.tail(), around: CGPoint(x: 58, y: 210), deg: sn(tf * (achieved ? 4.5 : 2.2)) * 6)

        // --- 腿（后腿在前、前腿在后，简化为同层） ---
        ctx.fill(LlamaGeom.legs(), with: .color(skin.legColor))
        for cx in [92, 114, 174, 196] {
            ctx.fill(LlamaGeom.hoof(CGFloat(cx)), with: .color(skin.legColor))
        }

        // --- 身体底色 ---
        var shape = LlamaGeom.body()
        shape.addPath(tail)
        shape.addPath(earL)
        shape.addPath(earR)
        ctx.fill(shape, with: .color(skin.bodyColor))

        // --- 彩色分层液体（表面带波浪，裁切在身体内） ---
        var bands: [(UInt32, CGFloat, CGFloat)] = []
        var used: CGFloat = 0
        for e in entries {
            if used >= 340 { break }
            var hh = CGFloat(e.ml) / CGFloat(g) * 340
            if used + hh > 340 { hh = 340 - used }
            if hh <= 0 { continue }
            bands.append((DrinkCatalog.type(e.drinkId).colorHex, 340 - used - hh, hh))
            used += hh
        }
        if !bands.isEmpty {
            let surfaceY = 340 - used
            let amp: CGFloat = 2.2
            let phase = tf * 2.2
            let waveLen: CGFloat = 68
            ctx.drawLayer { layer in
                layer.clip(to: shape)
                for (i, b) in bands.enumerated() {
                    if i == bands.count - 1 {
                        let bottomY = b.1 + b.2
                        var p = Path()
                        p.move(to: CGPoint(x: -20, y: bottomY))
                        var x: CGFloat = -20
                        while x <= 320 {
                            p.addLine(to: CGPoint(x: x, y: surfaceY + amp * sn(x / waveLen + phase)))
                            x += 4
                        }
                        p.addLine(to: CGPoint(x: 320, y: bottomY))
                        p.closeSubpath()
                        layer.fill(p, with: .color(Color(hex: b.0)))
                        var line = Path()
                        var first = true
                        x = -20
                        while x <= 320 {
                            let pt = CGPoint(x: x, y: surfaceY + amp * sn(x / waveLen + phase))
                            if first { line.move(to: pt); first = false } else { line.addLine(to: pt) }
                            x += 4
                        }
                        layer.stroke(line, with: .color(Color.white.opacity(0.35)), lineWidth: 1.6)
                    } else {
                        layer.fill(Path(CGRect(x: -20, y: b.1 - 0.4, width: 340, height: b.2 + 0.8)),
                                   with: .color(Color(hex: b.0)))
                    }
                }
            }
        }

        // --- 装饰毯 ---
        let blanket = Path(roundedRect: CGRect(x: 62, y: 176, width: 106, height: 54), cornerRadius: 14)
        ctx.fill(blanket, with: .color(Color(hex: 0xF6B26B)))
        for i in 0..<5 {
            let x = 70 + CGFloat(i) * 21
            var tri = Path()
            tri.move(to: CGPoint(x: x, y: 228))
            tri.addLine(to: CGPoint(x: x + 7, y: 238))
            tri.addLine(to: CGPoint(x: x + 14, y: 228))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(Color(hex: 0xF6B26B)))
        }
        let medallion = Circle().path(in: CGRect(x: 98, y: 184, width: 38, height: 38))
        ctx.fill(medallion, with: .color(Color(hex: 0x7A6BB0)))
        let medallionInner = Circle().path(in: CGRect(x: 108, y: 194, width: 18, height: 18))
        ctx.fill(medallionInner, with: .color(Color(hex: 0xF6D26B)))

        // --- 口鼻 / 耳内（肤色盖在液体之上） ---
        ctx.fill(LlamaGeom.ellipse(246, 90, 19, 14), with: .color(skin.faceColor))
        ctx.fill(LlamaGeom.capsule(208, 46, 7, 26, -10), with: .color(skin.faceColor.opacity(0.85)))
        ctx.fill(LlamaGeom.capsule(232, 44, 7, 26, 8), with: .color(skin.faceColor.opacity(0.85)))

        // --- 眼睛 / 鼻子 / 嘴 / 腮红 ---
        let eyeC = CGPoint(x: 224, y: 76)
        if achieved {
            var arc = Path()
            arc.addArc(center: eyeC, radius: 4.4, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
            ctx.stroke(arc, with: .color(Color(hex: 0x24323E)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        } else {
            let open = eyeOpenness(t)
            if open > 0.3 {
                let rect = CGRect(x: eyeC.x - 3, y: eyeC.y - 4.4 * open, width: 6, height: 8.8 * open)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Color(hex: 0x24323E)))
                if open > 0.8 {
                    ctx.fill(Path(ellipseIn: CGRect(x: eyeC.x - 2.1, y: eyeC.y - 3.6, width: 2.4, height: 2.4)),
                             with: .color(Color.white.opacity(0.9)))
                }
            } else {
                ctx.fill(Path(roundedRect: CGRect(x: eyeC.x - 3.4, y: eyeC.y - 1, width: 6.8, height: 2), cornerRadius: 1),
                         with: .color(Color(hex: 0x24323E)))
            }
        }
        // 鼻子
        ctx.fill(Circle().path(in: CGRect(x: 250.5, y: 82.5, width: 3.6, height: 3.6)),
                 with: .color(Color(hex: 0x24323E)))
        // 嘴
        var smile = Path()
        smile.addArc(center: CGPoint(x: 244, y: 91), radius: 6.5,
                     startAngle: .degrees(25), endAngle: .degrees(155), clockwise: false)
        ctx.stroke(smile, with: .color(Color(hex: 0x24323E)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        // 腮红
        ctx.fill(Path(ellipseIn: CGRect(x: 214, y: 87, width: 10, height: 5)),
                 with: .color(Color(hex: 0xF48FB1).opacity(0.35)))

        // --- 目标达成时环绕的小星星 ---
        if achieved {
            var pc = ctx
            for i in 0..<6 {
                let ang = tf * 0.8 + CGFloat(i) * (.pi / 3)
                let pt = CGPoint(x: 150 + cs(ang) * 138, y: 170 + sn(ang) * 152)
                pc.opacity = 0.35 + 0.35 * Double(sn(tf * 3 + CGFloat(i)))
                pc.draw(Text("✨").font(.system(size: 12)), at: pt, anchor: .center)
            }
        }

        // --- 喝一口时往上飘的小水滴 / 泡泡 ---
        if let d = lastDrinkAt {
            let e = CGFloat(now.timeIntervalSince(d))
            if e >= 0 && e < 1.1 {
                let p = e / 1.1
                let icons = ["💧", "✨", "💧", "🫧"]
                for i in 0..<4 {
                    var pc = ctx
                    pc.opacity = Double(max(0, 1 - p))
                    let x = 196 + CGFloat(i) * 16 + sn(p * 5 + CGFloat(i)) * 5
                    let y = 36 - p * 44 - CGFloat(i % 2) * 8
                    pc.draw(Text(icons[i]).font(.system(size: 13)), at: CGPoint(x: x, y: y), anchor: .center)
                }
            }
        }
    }

    private func eyeOpenness(_ t: TimeInterval) -> CGFloat {
        let cycle = CGFloat(t.truncatingRemainder(dividingBy: 4.4))
        if cycle < 0.18 {
            return 1 - sn(cycle / 0.18 * .pi)
        }
        return 1
    }
}
