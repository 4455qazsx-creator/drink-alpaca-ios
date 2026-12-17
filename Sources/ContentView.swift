import SwiftUI
import UIKit

final class HomeUI: ObservableObject {
    @Published var pickerDrink: DrinkType?
    @Published var showHistory = false
    @Published var showSettings = false
    @Published var showRemaining = false
    @Published var pokeAt: Date?
    var lastLongPressAt: Date?
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var ui = HomeUI()

    private let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    private let dayNumFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "d"
        return f
    }()

    var body: some View {
        ZStack {
            backgroundScene
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                header
                    .padding(.top, 6)

                dropBadge
                    .padding(.top, 14)

                llamaArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 2)

                quickRow
                    .padding(.horizontal, 12)

                banner
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
            }

            if ui.showHistory {
                HistorySheet(onClose: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        ui.showHistory = false
                    }
                }, onAddDrink: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        ui.showHistory = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                            ui.pickerDrink = DrinkCatalog.type("water")
                        }
                    }
                })
                .ignoresSafeArea(.container, edges: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(10)
            }

            if ui.showSettings {
                SettingsSheet(onClose: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        ui.showSettings = false
                    }
                })
                .ignoresSafeArea(.container, edges: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(11)
            }

            if let drink = ui.pickerDrink {
                DrinkSheet(drink: drink, onClose: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        ui.pickerDrink = nil
                    }
                })
                .ignoresSafeArea(.container, edges: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(12)
            }

            if model.celebrate {
                CelebrationOverlay()
                    .zIndex(20)
            }

            if model.reminderPopup != nil && !model.celebrate {
                reminderCard
                    .zIndex(25)
            }

            if let toast = model.toastText {
                toastView(toast)
                    .zIndex(30)
            }
        }
    }

    // MARK: Background scene（安第斯山草原：太阳、飘云、远山、草地）
    // 颜色都压得很淡，只做氛围，不抢羊驼和数字的注意力。
    // 喝得越多，太阳升得越高、草地越绿——进度藏在背景里。

    private var backgroundScene: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let t = timeline.date.timeIntervalSinceReferenceDate
                let progress = min(1, Double(model.percentToday) / 100.0)

                ZStack {
                    LinearGradient(colors: [Color(hex: 0xFFF6E8), Color(hex: 0xEAF6FF), Color(hex: 0xDDEDFB)],
                                   startPoint: .top, endPoint: .bottom)

                    // 太阳 + 光晕，随今日进度慢慢升高
                    Circle()
                        .fill(Color(hex: 0xFFD66B).opacity(0.35))
                        .frame(width: 150, height: 150)
                        .blur(radius: 28)
                        .position(x: w * 0.84, y: h * CGFloat(0.30 - 0.14 * progress))
                    Circle()
                        .fill(Color(hex: 0xFFCE54).opacity(0.85))
                        .frame(width: 58, height: 58)
                        .position(x: w * 0.84, y: h * CGFloat(0.30 - 0.14 * progress))

                    // 飘云（三朵，速度/高度各不同，循环飘过）
                    cloud(width: 120, t: t, speed: 7, offset: 0, y: h * 0.16, screenW: w)
                    cloud(width: 84, t: t, speed: 10, offset: 260, y: h * 0.27, screenW: w)
                    cloud(width: 150, t: t, speed: 5, offset: 480, y: h * 0.10, screenW: w)

                    // 远山（两层，近的深一点）
                    HillShape(peak: 0.42)
                        .fill(Color(hex: 0xB9D9EE).opacity(0.55))
                        .frame(width: w, height: h * 0.30)
                        .position(x: w / 2, y: h * 0.80)
                    HillShape(peak: 0.62)
                        .fill(Color(hex: 0x9CC8E4).opacity(0.45))
                        .frame(width: w, height: h * 0.26)
                        .position(x: w / 2, y: h * 0.86)

                    // 草地（底部一整片，羊驼站在上面；进度越高越绿）
                    Ellipse()
                        .fill(Color(hex: progress > 0.6 ? 0xBFE8C8 : 0xD3EEDB))
                        .frame(width: w * 1.7, height: h * 0.34)
                        .position(x: w / 2, y: h * 1.06)

                    // 草地上的小花点缀
                    ForEach(0..<14, id: \.self) { i in
                        let seed = Double(i)
                        let fx = w * CGFloat(0.06 + 0.88 * (seed * 0.618).truncatingRemainder(dividingBy: 1))
                        let fy = h * CGFloat(0.90 + 0.08 * (seed * 0.381).truncatingRemainder(dividingBy: 1))
                        Circle()
                            .fill([Color(hex: 0xF48FB1), Color(hex: 0xFFD66B), Color.white][i % 3].opacity(0.8))
                            .frame(width: 5, height: 5)
                            .position(x: fx, y: fy)
                    }
                }
            }
        }
    }

    private func cloud(width: CGFloat, t: Double, speed: Double, offset: Double, y: CGFloat, screenW: CGFloat) -> some View {
        let span = Double(screenW) + 320
        let x = CGFloat((t * speed + offset).truncatingRemainder(dividingBy: span)) - 160
        return ZStack {
            Capsule().fill(Color.white.opacity(0.75))
                .frame(width: width, height: width * 0.30)
            Circle().fill(Color.white.opacity(0.75))
                .frame(width: width * 0.42, height: width * 0.42)
                .offset(x: -width * 0.20, y: -width * 0.10)
            Circle().fill(Color.white.opacity(0.75))
                .frame(width: width * 0.32, height: width * 0.32)
                .offset(x: width * 0.18, y: -width * 0.08)
        }
        .position(x: x, y: y)
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                    ui.showHistory = true
                }
            } label: {
                HStack(spacing: 5) {
                    Text("🔥").font(.system(size: 13))
                    Text("\(model.streakDays) 天")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color(hex: 0x4FC0E8)))
                .shadow(color: Color(hex: 0x4FC0E8).opacity(0.35), radius: 8, y: 3)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                    ui.showSettings = true
                }
            } label: {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Color(hex: 0x6B7C93))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.9)))
                    .shadow(color: Color.black.opacity(0.06), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Header amount

    private var header: some View {
        VStack(spacing: 4) {
            Text(ui.showRemaining ? "今日还差" : "今日目标")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(Color(hex: 0x22303C))

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(ui.showRemaining ? model.remainingToday : model.goal)")
                    .font(.system(size: 54, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0x1FA9DC))
                    .contentTransition(.numericText())
                Text("ml")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0x1FA9DC))
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.totalToday)

            Text(subtitleText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: 0x7C8A99))
        }
    }

    private var subtitleText: String {
        if model.totalToday >= model.goal {
            return "🎉 今日已喝 \(model.totalToday) ml · 目标达成"
        }
        if model.totalToday == 0 {
            return "点饮品调量 · 长按直接记录一杯 💧"
        }
        return "已喝 \(model.totalToday) ml · 还差 \(model.remainingToday) ml"
    }

    // MARK: Drop badge

    private var dropBadge: some View {
        ZStack {
            DropShape()
                .fill(
                    LinearGradient(colors: [Color(hex: 0xD8F0FF), Color(hex: 0xA8DDF8)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 74, height: 92)
                .overlay(
                    DropShape()
                        .stroke(Color(hex: 0x9CD2EF), lineWidth: 2)
                        .frame(width: 74, height: 92)
                )
            VStack(spacing: 0) {
                Text("\(model.percentToday)%")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0x2C9BD6))
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: model.percentToday)
                Image(systemName: "drop.fill")
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0x6FC3EE))
            }
            .offset(y: 8)
        }
    }

    // MARK: Llama

    private var llamaArea: some View {
        LlamaView(entries: model.todayEntries,
                  goal: model.goal,
                  lastDrinkAt: model.lastDrinkAt,
                  lastGoalAt: model.lastGoalAt,
                  pokeAt: ui.pokeAt,
                  skin: model.skinDef)
            .contentShape(Rectangle())
            .onTapGesture {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                ui.pokeAt = Date()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    ui.showRemaining.toggle()
                }
            }
    }

    // MARK: Quick drinks

    private let defaultMlById: [String: Int] = [
        "llama": 250, "water": 250, "greentea": 300, "coffee": 200, "juice": 250,
        "milk": 250, "soda": 330, "milktea": 500, "coconut": 330, "tea": 300
    ]

    // 底部饮品：全部 10 种横向滑动（第 6 个露出一半，暗示可以滑）
    // 点按 = 打开面板调量；长按 = 直接按默认量记录一杯（降低记录成本）
    private var quickRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(DrinkCatalog.all) { t in
                    Button {
                        openPicker(t)
                    } label: {
                        VStack(spacing: 4) {
                            DrinksIconView(type: t, size: 52)
                            Text(t.name)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(hex: 0x22303C))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text("\(defaultMlById[t.id] ?? 250)ml")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Color(hex: 0x9AA6B4))
                        }
                        .frame(width: 68)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45)
                            .onEnded { _ in quickAdd(t) }
                    )
                }
            }
            .padding(.horizontal, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.white.opacity(0.88))
                .shadow(color: Color.black.opacity(0.05), radius: 10, y: 3)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func quickAdd(_ t: DrinkType) {
        ui.lastLongPressAt = Date()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
            model.add(drinkId: t.id, ml: defaultMlById[t.id] ?? 250)
        }
    }

    private func openPicker(_ t: DrinkType) {
        // 长按刚记录完时，松手触发的点按不要再打开面板
        if let last = ui.lastLongPressAt, Date().timeIntervalSince(last) < 0.6 {
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
            ui.pickerDrink = t
        }
    }

    // MARK: Banner

    private var banner: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                ui.showHistory = true
            }
        } label: {
            HStack(spacing: 10) {
                Text(model.totalToday >= model.goal ? "🏆" : "🎯")
                    .font(.system(size: 22))
                VStack(alignment: .leading, spacing: 3) {
                    Text(bannerTitle)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: 0x16534A))
                    Text("本周达标 \(model.achievedDaysInLastWeek()) 天 · 点此查看记录 →")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: 0x3E8F80))
                }
                Spacer()
                VStack(spacing: 1) {
                    Text(weekdayFormatter.string(from: Date()))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: 0x3E8F80))
                    Text(dayNumFormatter.string(from: Date()))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0x16534A))
                }
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.8)))
            }
            .padding(.horizontal, 14)
            .frame(height: 66)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color(hex: 0xD6F4E8)))
            .shadow(color: Color(hex: 0x7FD8BC).opacity(0.25), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var bannerTitle: String {
        if model.totalToday >= model.goal {
            return "今日目标已达成！"
        }
        if model.streakDays == 0 {
            return "今天开始喝水打卡吧"
        }
        return "已坚持 \(model.streakDays) 天"
    }

    // MARK: Reminder card

    private var reminderCard: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("🦙").font(.system(size: 30))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.reminderPopup ?? "该喝水啦！")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(hex: 0x1B2B3A))
                        Text("今天已喝 \(model.totalToday) ml，还差 \(model.remainingToday) ml～")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: 0x8A929D))
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    Button {
                        model.drinkDefaultFromReminder()
                    } label: {
                        Text("💧 喝一杯 \(model.store.settings.defaultMl) ml")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x2FB3E3)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        model.snooze(minutes: 10)
                    } label: {
                        Text("10 分钟后再提醒")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(hex: 0x5B6672))
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF1F3F5)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.16), radius: 16, y: 6)
            )
            .padding(.horizontal, 12)
            .padding(.top, 6)

            Spacer(minLength: 0)
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: Toast

    private func toastView(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color(hex: 0x22303C).opacity(0.92)))
                .padding(.bottom, 120)
        }
        .transition(.opacity)
        .allowsHitTesting(false)
    }
}

// MARK: - 按压缩放（饮品按钮按下时轻轻缩一下，松手弹回）

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - 山丘形状（背景远山）

struct HillShape: Shape {
    var peak: CGFloat  // 山顶在横向的位置（0~1）

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + rect.width * peak, y: rect.minY),
                       control: CGPoint(x: rect.minX + rect.width * (peak - 0.28), y: rect.minY + rect.height * 0.25))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                       control: CGPoint(x: rect.minX + rect.width * (peak + 0.30), y: rect.minY + rect.height * 0.30))
        p.closeSubpath()
        return p
    }
}

// MARK: - 水滴形状

struct DropShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        let cx = w / 2
        p.move(to: CGPoint(x: cx, y: 0))
        p.addCurve(to: CGPoint(x: w, y: h * 0.62),
                   control1: CGPoint(x: cx + w * 0.12, y: h * 0.18),
                   control2: CGPoint(x: w, y: h * 0.36))
        p.addArc(center: CGPoint(x: cx, y: h * 0.62), radius: w / 2,
                 startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.addCurve(to: CGPoint(x: cx, y: 0),
                   control1: CGPoint(x: 0, y: h * 0.36),
                   control2: CGPoint(x: cx - w * 0.12, y: h * 0.18))
        p.closeSubpath()
        return p
    }
}

// MARK: - 目标达成庆祝页

struct CelebrationOverlay: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            Color.white.opacity(0.96)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                Text("🎉 今日目标达成 🎉")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0x1FA9DC))
                LlamaView(entries: model.todayEntries,
                          goal: model.goal,
                          lastDrinkAt: model.lastDrinkAt,
                          lastGoalAt: model.lastGoalAt,
                          skin: model.skinDef)
                    .frame(width: 240, height: 300)
                Text("今天已经喝了 \(model.totalToday) ml，羊驼为你骄傲 🦙")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Color(hex: 0x5B6672))
                Text("轻点任意处关闭")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: 0xA6ABB3))
                    .padding(.top, 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.dismissCelebration()
        }
        .transition(.opacity)
    }
}
