import SwiftUI

// MARK: - 通用小组件

struct GrabberBar: View {
    var body: some View {
        Capsule()
            .fill(Color(hex: 0xE3E6EA))
            .frame(width: 40, height: 5)
            .padding(.top, 10)
    }
}

struct SheetCloseButton: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Color(hex: 0x9AA0A8))
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color(hex: 0xF1F3F5)))
        }
        .buttonStyle(.plain)
    }
}

struct RoundStepButton: View {
    let systemName: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Color(hex: 0x5B6672))
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color(hex: 0xF1F3F5)))
        }
        .buttonStyle(.plain)
    }
}

struct PillButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color(hex: 0x1FA9DC))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color(hex: 0xE3F4FB)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 喝水记录面板

final class DrinkSheetUI: ObservableObject {
    @Published var selectedId: String
    @Published var ml: Double = 250
    var didInitDefault = false

    init(initialId: String) {
        selectedId = initialId
    }
}

struct DrinkSheet: View {
    @EnvironmentObject var model: AppModel
    var onClose: () -> Void
    @StateObject private var ui: DrinkSheetUI

    init(drink: DrinkType, onClose: @escaping () -> Void) {
        self.onClose = onClose
        _ui = StateObject(wrappedValue: DrinkSheetUI(initialId: drink.id))
    }

    private var selected: DrinkType {
        DrinkCatalog.type(ui.selectedId)
    }

    private var fillFraction: CGFloat {
        CGFloat(min(max(ui.ml, 50), 600)) / 600.0
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.38)
                .onTapGesture { onClose() }

            card
        }
        .onAppear {
            if !ui.didInitDefault {
                ui.didInitDefault = true
                ui.ml = Double(min(max(model.store.settings.defaultMl, 50), 600))
            }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            GrabberBar()

            HStack {
                Text("喝水记录")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Color(hex: 0x1B2B3A))
                Spacer()
                SheetCloseButton(action: onClose)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(DrinkCatalog.all) { t in
                        drinkChip(t)
                    }
                }
                .padding(.horizontal, 22)
            }
            .padding(.vertical, 14)

            // 会随水量上涨的杯子
            ZStack(alignment: .bottom) {
                Trapezoid(topRatio: 1.0, bottomRatio: 0.68, corner: 12)
                    .fill(Color(hex: 0xEEF4F8))
                Rectangle()
                    .fill(selected.color)
                    .frame(height: 148 * fillFraction)
                    .offset(y: -2)
            }
            .frame(width: 118, height: 148)
            .clipShape(Trapezoid(topRatio: 1.0, bottomRatio: 0.68, corner: 12))
            .padding(.top, 2)

            Text("\(Int(ui.ml))ml")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x1FA9DC))
                .padding(.top, 10)

            HStack(spacing: 12) {
                RoundStepButton(systemName: "minus") { setMl(ui.ml - 10) }
                Slider(value: Binding(get: { ui.ml },
                                      set: { ui.ml = (($0 / 10).rounded()) * 10 }),
                       in: 50...600, step: 10)
                    .tint(Color(hex: 0x35B6E8))
                RoundStepButton(systemName: "plus") { setMl(ui.ml + 10) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)

            HStack(spacing: 8) {
                ForEach([100, 150, 250, 350, 500], id: \.self) { v in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            ui.ml = Double(v)
                        }
                    } label: {
                        Text("\(v)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Int(ui.ml) == v ? .white : Color(hex: 0x5B6672))
                            .frame(width: 52, height: 28)
                            .background(Capsule().fill(Int(ui.ml) == v ? Color(hex: 0x35B6E8) : Color(hex: 0xF2F4F6)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 12)

            Button {
                let value = Int(ui.ml)
                let drinkId = ui.selectedId
                onClose()
                DispatchQueue.main.async {
                    model.add(drinkId: drinkId, ml: value)
                }
            } label: {
                Text("＋ 喝水 \(Int(ui.ml)) ml")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(Color(hex: 0x2FB3E3)))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 30)
        }
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30,
                                   bottomLeadingRadius: 0,
                                   bottomTrailingRadius: 0,
                                   topTrailingRadius: 30)
                .fill(Color.white)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 20, y: -4)
    }

    private func drinkChip(_ t: DrinkType) -> some View {
        let isSelected = (t.id == ui.selectedId)
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                ui.selectedId = t.id
            }
        } label: {
            HStack(spacing: 6) {
                DrinksIconView(type: t, size: 24)
                Text(t.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isSelected ? .white : Color(hex: 0x4A5560))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(isSelected ? Color(hex: 0x22303C) : Color(hex: 0xF2F4F6)))
        }
        .buttonStyle(.plain)
    }

    private func setMl(_ v: Double) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            ui.ml = min(600, max(50, v))
        }
    }
}

// MARK: - 历史记录面板

struct HistorySheet: View {
    @EnvironmentObject var model: AppModel
    var onClose: () -> Void
    var onAddDrink: () -> Void

    private let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEE"
        return f
    }()

    private let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.38)
                .onTapGesture { onClose() }

            VStack(spacing: 0) {
                GrabberBar()

                HStack {
                    Text("喝水记录")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Color(hex: 0x1B2B3A))
                    Spacer()
                    SheetCloseButton(action: onClose)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)

                Text("\(dateFormatter.string(from: Date())) · 已喝 \(model.totalToday) ml · 完成 \(model.percentToday)%")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: 0x1FA9DC))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                    .padding(.top, 8)

                Text("本月已喝 \(String(format: "%.1f", Double(model.monthTotal()) / 1000.0)) L · 本月达标 \(model.monthAchievedDays()) 天")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Color(hex: 0x9AA1AA))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                    .padding(.top, 3)

                weekStrip
                    .padding(.horizontal, 22)
                    .padding(.top, 14)

                Divider()
                    .padding(.horizontal, 22)
                    .padding(.top, 14)

                if model.todayEntries.isEmpty {
                    VStack(spacing: 10) {
                        Text("🦙").font(.system(size: 44))
                        Text("今天还没有喝水记录")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(hex: 0x6B7480))
                        Text("点下面的按钮补记一杯吧～")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: 0x9AA1AA))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(model.todayEntries.reversed())) { e in
                                entryRow(e)
                                Divider().padding(.leading, 44)
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 6)
                    }
                    .frame(maxHeight: 290)
                }

                Spacer(minLength: 0)

                Button(action: onAddDrink) {
                    Text("＋ 补记一杯")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: 0x1FA9DC))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Capsule().fill(Color(hex: 0xE3F4FB)))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .frame(height: 600)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 30,
                                       bottomLeadingRadius: 0,
                                       bottomTrailingRadius: 0,
                                       topTrailingRadius: 30)
                    .fill(Color.white)
            )
            .shadow(color: Color.black.opacity(0.12), radius: 20, y: -4)
        }
    }

    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { idx in
                let offset = 6 - idx
                let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
                let total = model.total(for: date)
                let achieved = total >= model.goal
                let isToday = (offset == 0)
                VStack(spacing: 5) {
                    Text(isToday ? "今天" : weekdayFormatter.string(from: date))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(isToday ? Color(hex: 0x1FA9DC) : Color(hex: 0x9AA1AA))
                    ZStack {
                        Circle()
                            .fill(achieved ? Color(hex: 0x35B6E8) : Color(hex: 0xF2F4F6))
                        if achieved {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Text("\(Calendar.current.component(.day, from: date))")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Color(hex: 0x8A9099))
                        }
                    }
                    .frame(width: 32, height: 32)
                    Text("\(total)")
                        .font(.system(size: 9))
                        .foregroundColor(Color(hex: 0xA6ABB3))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func entryRow(_ e: DrinkEntry) -> some View {
        let t = DrinkCatalog.type(e.drinkId)
        return HStack(spacing: 10) {
            DrinksIconView(type: t, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(t.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(hex: 0x22303C))
                Text(timeFormatter.string(from: e.time))
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: 0x9AA1AA))
            }
            Spacer()
            Text("\(e.ml)ml")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color(hex: 0x22303C))
            Button {
                withAnimation(.easeOut(duration: 0.2)) {
                    model.deleteEntry(e.id)
                }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(hex: 0xE5484D))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color(hex: 0xFDECEC)))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 9)
    }
}

// MARK: - 设置面板

final class SettingsUI: ObservableObject {
    @Published var confirmClear = false
}

struct SettingsSheet: View {
    @EnvironmentObject var model: AppModel
    var onClose: () -> Void
    @StateObject private var ui = SettingsUI()

    private let hhmmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.38)
                .onTapGesture { onClose() }

            VStack(spacing: 0) {
                GrabberBar()

                HStack {
                    Text("设置")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Color(hex: 0x1B2B3A))
                    Spacer()
                    SheetCloseButton(action: onClose)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)

                ScrollView {
                    VStack(spacing: 12) {
                        // 基本设置
                        VStack(spacing: 0) {
                            row("每日目标") {
                                HStack(spacing: 8) {
                                    RoundStepButton(systemName: "minus") {
                                        model.store.settings.goal = max(500, model.store.settings.goal - 100)
                                    }
                                    Text("\(model.store.settings.goal) ml")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(Color(hex: 0x1FA9DC))
                                        .frame(width: 82)
                                    RoundStepButton(systemName: "plus") {
                                        model.store.settings.goal = min(5000, model.store.settings.goal + 100)
                                    }
                                }
                            }
                            Divider()
                            row("提醒间隔") {
                                Picker("", selection: intervalBinding) {
                                    ForEach([15, 30, 45, 60, 90, 120], id: \.self) { m in
                                        Text("\(m) 分钟").tag(m)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 110)
                            }
                            Divider()
                            row("提醒时段") {
                                HStack(spacing: 4) {
                                    hourPicker([6, 7, 8, 9, 10, 11], selection: startBinding)
                                    Text("–").foregroundColor(Color(hex: 0x9AA1AA))
                                    hourPicker([20, 21, 22, 23, 24], selection: endBinding)
                                }
                            }
                            Divider()
                            row("每杯默认量") {
                                HStack(spacing: 8) {
                                    RoundStepButton(systemName: "minus") {
                                        model.store.settings.defaultMl = max(100, model.store.settings.defaultMl - 50)
                                    }
                                    Text("\(model.store.settings.defaultMl) ml")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(Color(hex: 0x1FA9DC))
                                        .frame(width: 76)
                                    RoundStepButton(systemName: "plus") {
                                        model.store.settings.defaultMl = min(600, model.store.settings.defaultMl + 50)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF7F8FA)))

                        // 提醒操作
                        VStack(spacing: 0) {
                            if let until = model.store.settings.pausedUntil, until > Date() {
                                row("已暂停至 \(hhmmFormatter.string(from: until))") {
                                    PillButton(title: "恢复提醒") { model.resumeReminders() }
                                }
                            } else {
                                row("暂停提醒") {
                                    HStack(spacing: 8) {
                                        PillButton(title: "1 小时") { model.pause(minutes: 60) }
                                        PillButton(title: "2 小时") { model.pause(minutes: 120) }
                                    }
                                }
                            }
                            Divider()
                            row("通知权限") {
                                HStack(spacing: 8) {
                                    Text(model.notificationsAllowed ? "已允许" : "未授权")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(model.notificationsAllowed ? Color(hex: 0x2E9E6B) : Color(hex: 0xC98A3D))
                                    if !model.notificationsAllowed {
                                        PillButton(title: "去开启") { model.enableNotifications() }
                                    }
                                    PillButton(title: "测试提醒") { model.sendTestReminder() }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF7F8FA)))

                        Button {
                            ui.confirmClear = true
                        } label: {
                            Text("清空今天的记录")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(hex: 0xE5484D))
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xFDECEC)))
                        }
                        .buttonStyle(.plain)

                        Text("喝水羊驼 · iOS 自用版 v1.0\n数据只保存在这台手机上")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: 0xA6ABB3))
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                            .padding(.bottom, 30)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                }
            }
            .frame(height: 600)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 30,
                                       bottomLeadingRadius: 0,
                                       bottomTrailingRadius: 0,
                                       topTrailingRadius: 30)
                    .fill(Color.white)
            )
            .shadow(color: Color.black.opacity(0.12), radius: 20, y: -4)
            .alert("清空今天的记录？", isPresented: $ui.confirmClear) {
                Button("清空", role: .destructive) { model.clearToday() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("清空后今天的饮水量会归零，无法撤销。")
            }
        }
    }

    private func row<T: View>(_ title: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Color(hex: 0x2A3742))
            Spacer()
            trailing()
        }
        .padding(.vertical, 10)
    }

    private func hourPicker(_ hours: [Int], selection: Binding<Int>) -> some View {
        Picker("", selection: selection) {
            ForEach(hours, id: \.self) { h in
                Text(String(format: "%02d:00", h)).tag(h)
            }
        }
        .labelsHidden()
        .frame(width: 72)
    }

    private var intervalBinding: Binding<Int> {
        Binding(get: { model.store.settings.interval },
                set: { newValue in
                    model.store.settings.interval = newValue
                    model.resetReminderClock()
                })
    }

    private var startBinding: Binding<Int> {
        Binding(get: { model.store.settings.activeStart },
                set: { model.store.settings.activeStart = $0 })
    }

    private var endBinding: Binding<Int> {
        Binding(get: { model.store.settings.activeEnd },
                set: { model.store.settings.activeEnd = $0 })
    }
}
