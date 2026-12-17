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
    @Published var entryDate: Date
    @Published var dragBase: Double?
    var didInitDefault = false

    init(initialId: String, initialDate: Date) {
        selectedId = initialId
        entryDate = initialDate
    }
}

struct DrinkSheet: View {
    @EnvironmentObject var model: AppModel
    var onClose: () -> Void
    var editingEntry: DrinkEntry?
    @StateObject private var ui: DrinkSheetUI

    init(drink: DrinkType, initialDate: Date = Date(), editingEntry: DrinkEntry? = nil,
         onClose: @escaping () -> Void) {
        self.onClose = onClose
        self.editingEntry = editingEntry
        _ui = StateObject(wrappedValue: DrinkSheetUI(initialId: editingEntry?.drinkId ?? drink.id,
                                                     initialDate: editingEntry?.time ?? initialDate))
    }

    private var selected: DrinkType {
        model.drinkType(ui.selectedId)
    }

    private var recentMl: [Int] {
        let presets = [100, 250, 350, 500, 750]
        return model.recentMl.filter { !presets.contains($0) }
    }

    private var fillFraction: CGFloat {
        CGFloat(min(max(ui.ml, 50), 1000)) / 1000.0
    }

    private var earliestDate: Date {
        Calendar.current.date(byAdding: .day, value: -59, to: Date()) ?? Date()
    }

    // 下午喝含咖啡因的、或含糖饮品时，轻轻提醒一句（不拦着记）
    private var healthHint: String? {
        let hour = Calendar.current.component(.hour, from: ui.entryDate)
        if ["coffee", "greentea", "tea", "milktea"].contains(ui.selectedId) && hour >= 16 {
            return "下午了，咖啡因可能影响今晚睡眠 🌙"
        }
        if ["soda", "milktea", "juice"].contains(ui.selectedId) {
            return "含糖饮品，记得也补充白水哦"
        }
        return nil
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
                ui.ml = Double(editingEntry?.ml ?? model.usualMl(for: ui.selectedId))
            }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            GrabberBar()

            HStack {
                Text(editingEntry == nil ? "喝水记录" : "编辑记录")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Color(hex: 0x1B2B3A))
                Spacer()
                SheetCloseButton(action: onClose)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(model.allDrinks) { t in
                        drinkChip(t)
                    }
                }
                .padding(.horizontal, 22)
            }
            .padding(.vertical, 12)

            // 近期常用杯量（一键复用）
            if !recentMl.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(recentMl, id: \.self) { v in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    ui.ml = Double(v)
                                }
                            } label: {
                                Text("\(v)ml")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Int(ui.ml) == v ? .white : Color(hex: 0x5B6672))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Int(ui.ml) == v ? Color(hex: 0x35B6E8) : Color(hex: 0xF2F4F6)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 22)
                }
                .padding(.bottom, 4)
            }

            // 会随水量上涨的杯子（上下拖动可调量）
            ZStack(alignment: .bottom) {
                Trapezoid(topRatio: 1.0, bottomRatio: 0.68, corner: 12)
                    .fill(Color(hex: 0xEEF4F8))
                LiquidWave(fillFraction: fillFraction, color: selected.color)
            }
            .frame(width: 118, height: 148)
            .clipShape(Trapezoid(topRatio: 1.0, bottomRatio: 0.68, corner: 12))
            .padding(.top, 2)
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { v in
                        if ui.dragBase == nil { ui.dragBase = ui.ml }
                        let next = (ui.dragBase ?? ui.ml) + (-v.translation.height / 18.0) * 10
                        ui.ml = min(1000, max(50, (next / 10).rounded() * 10))
                    }
                    .onEnded { _ in ui.dragBase = nil }
            )

            Text("\(Int(ui.ml))ml")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x1FA9DC))
                .padding(.top, 10)

            HStack(spacing: 12) {
                RoundStepButton(systemName: "minus") { setMl(ui.ml - 10) }
                Slider(value: Binding(get: { ui.ml },
                                      set: { ui.ml = (($0 / 10).rounded()) * 10 }),
                       in: 50...1000, step: 10)
                    .tint(Color(hex: 0x35B6E8))
                RoundStepButton(systemName: "plus") { setMl(ui.ml + 10) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)

            HStack(spacing: 8) {
                ForEach([100, 250, 350, 500, 750], id: \.self) { v in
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

            // 时间（补记/改时间都在这里选，不能选未来）
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(hex: 0x9AA6B4))
                Text("时间")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: 0x5B6672))
                DatePicker("", selection: $ui.entryDate, in: earliestDate...Date(),
                           displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)

            if let hint = healthHint {
                Text(hint)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color(hex: 0xC98A3D))
                    .padding(.top, 8)
            }

            Text("确认后记为「\(selected.name)」的常用量 · 长按图标直接记这个量")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Color(hex: 0x9AA6B4))
                .padding(.top, 8)

            Button {
                let value = Int(ui.ml)
                let drinkId = ui.selectedId
                let date = ui.entryDate
                let editing = editingEntry
                onClose()
                DispatchQueue.main.async {
                    if let editing = editing {
                        model.updateEntry(editing, drinkId: drinkId, ml: value, time: date)
                    } else {
                        model.add(drinkId: drinkId, ml: value, at: date)
                    }
                }
            } label: {
                Text(editingEntry == nil ? "＋ 喝水 \(Int(ui.ml)) ml" : "保存修改")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(Color(hex: 0x2FB3E3)))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 22)
            .padding(.top, 10)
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
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                ui.selectedId = t.id
                ui.ml = Double(model.usualMl(for: t.id))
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
            .background(Capsule().fill(isSelected ? Color(hex: 0x2FB3E3) : Color(hex: 0xF2F4F6)))
        }
        .buttonStyle(.plain)
    }

    private func setMl(_ v: Double) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            ui.ml = min(1000, max(50, v))
        }
    }
}

// MARK: - 历史记录面板

struct HistorySheet: View {
    @EnvironmentObject var model: AppModel
    var onClose: () -> Void

    @State private var selectedDate = Date()
    @State private var showAddSheet = false
    @State private var editingEntry: DrinkEntry?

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

    private var dayEntries: [DrinkEntry] { model.entries(for: selectedDate) }
    private var dayTotal: Int { model.total(for: selectedDate) }
    private var dayPercent: Int { min(100, dayTotal * 100 / max(model.goal, 1)) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }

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
                    if isToday {
                        Button {
                            model.undoLast()
                        } label: {
                            Text("撤销上一杯")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color(hex: 0x5B6672))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color(hex: 0xF1F3F5)))
                        }
                        .buttonStyle(.plain)
                    }
                    SheetCloseButton(action: onClose)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)

                Text("\(dateFormatter.string(from: selectedDate)) · 已喝 \(dayTotal) ml · 完成 \(dayPercent)%")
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

                if dayEntries.isEmpty {
                    VStack(spacing: 10) {
                        Text("🦙").font(.system(size: 44))
                        Text(isToday ? "今天还没有喝水记录" : "这一天没有喝水记录")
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
                            ForEach(Array(dayEntries.reversed())) { e in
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

                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        showAddSheet = true
                    }
                } label: {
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

            if showAddSheet {
                DrinkSheet(drink: model.drinkType("water"), initialDate: defaultAddDate) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        showAddSheet = false
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(10)
            }

            if let entry = editingEntry {
                DrinkSheet(drink: model.drinkType(entry.drinkId), editingEntry: entry) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        editingEntry = nil
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(11)
            }
        }
    }

    // 补记默认时间：今天就用现在，过去的日子默认中午（可在面板里改）
    private var defaultAddDate: Date {
        if isToday { return Date() }
        return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: selectedDate) ?? selectedDate
    }

    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { idx in
                let offset = 6 - idx
                let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
                let total = model.total(for: date)
                let achieved = total >= model.goal
                let isSelected = Calendar.current.isDate(date, inSameDayAs: selectedDate)
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        selectedDate = date
                    }
                } label: {
                    VStack(spacing: 5) {
                        Text(offset == 0 ? "今天" : weekdayFormatter.string(from: date))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(isSelected ? Color(hex: 0x1FA9DC) : Color(hex: 0x9AA1AA))
                        ZStack {
                            Circle()
                                .fill(achieved ? Color(hex: 0x35B6E8) : Color(hex: 0xF2F4F6))
                                .overlay(Circle().stroke(Color(hex: 0x1FA9DC), lineWidth: isSelected ? 2 : 0))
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
                .buttonStyle(.plain)
            }
        }
    }

    private func entryRow(_ e: DrinkEntry) -> some View {
        let t = model.drinkType(e.drinkId)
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
                    model.deleteEntry(e.id, date: selectedDate)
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
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                editingEntry = e
            }
        }
    }
}

// MARK: - 设置面板

final class SettingsUI: ObservableObject {
    @Published var confirmClear = false
    @Published var newDrinkName = ""
    @Published var newDrinkColorHex: UInt32 = 0x35B6E8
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
                            row("体重") {
                                HStack(spacing: 8) {
                                    RoundStepButton(systemName: "minus") {
                                        let w = model.store.settings.weightKg
                                        model.store.settings.weightKg = w <= 0 ? 60 : max(30, w - 1)
                                    }
                                    Text(model.store.settings.weightKg > 0 ? "\(model.store.settings.weightKg) kg" : "未设置")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(Color(hex: 0x1FA9DC))
                                        .frame(width: 76)
                                    RoundStepButton(systemName: "plus") {
                                        let w = model.store.settings.weightKg
                                        model.store.settings.weightKg = w <= 0 ? 60 : min(150, w + 1)
                                    }
                                }
                            }
                            if let suggested = model.suggestedGoal {
                                HStack {
                                    Text("按体重建议目标约 \(suggested) ml")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(Color(hex: 0x8A929D))
                                    Spacer()
                                    PillButton(title: "应用") {
                                        model.store.settings.goal = suggested
                                    }
                                }
                                .padding(.bottom, 10)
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
                                        model.store.settings.defaultMl = min(1000, model.store.settings.defaultMl + 50)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF7F8FA)))

                        // 羊驼皮肤
                        VStack(spacing: 10) {
                            HStack {
                                Text("羊驼皮肤")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(Color(hex: 0x2A3742))
                                Spacer()
                            }
                            HStack(spacing: 14) {
                                ForEach(SkinDef.all) { skin in
                                    let unlocked = model.isUnlocked(skin)
                                    let selected = model.store.settings.skin == skin.id
                                    Button {
                                        model.selectSkin(skin.id)
                                    } label: {
                                        VStack(spacing: 5) {
                                            ZStack {
                                                Circle()
                                                    .fill(skin.bodyColor)
                                                    .frame(width: 38, height: 38)
                                                    .overlay(Circle().stroke(Color(hex: 0x1FA9DC), lineWidth: selected ? 2.5 : 0))
                                                if !unlocked {
                                                    Image(systemName: "lock.fill")
                                                        .font(.system(size: 12, weight: .bold))
                                                        .foregroundColor(Color(hex: 0x5B6672))
                                                }
                                            }
                                            Text(unlocked ? skin.name : skin.unlockText)
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundColor(Color(hex: 0x8A929D))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.7)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF7F8FA)))

                        // 自定义饮品
                        VStack(alignment: .leading, spacing: 10) {
                            Text("我的饮品")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Color(hex: 0x2A3742))
                            ForEach(model.store.settings.customDrinks) { drink in
                                HStack(spacing: 8) {
                                    Circle().fill(Color(hex: drink.colorHex))
                                        .frame(width: 14, height: 14)
                                    Text(drink.name)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Color(hex: 0x22303C))
                                    Spacer()
                                    Button {
                                        model.deleteCustomDrink(drink.id)
                                    } label: {
                                        Image(systemName: "minus")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(Color(hex: 0xE5484D))
                                            .frame(width: 26, height: 26)
                                            .background(Circle().fill(Color(hex: 0xFDECEC)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            HStack(spacing: 8) {
                                TextField("新饮品名称，如豆浆", text: $ui.newDrinkName)
                                    .font(.system(size: 14))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                                PillButton(title: "添加") {
                                    model.addCustomDrink(name: ui.newDrinkName, colorHex: ui.newDrinkColorHex)
                                    ui.newDrinkName = ""
                                }
                            }
                            HStack(spacing: 10) {
                                ForEach([UInt32(0x35B6E8), 0xF48FB1, 0x8BC34A, 0xFFA726, 0x7A5340, 0x2EC4B6], id: \.self) { hex in
                                    Button {
                                        ui.newDrinkColorHex = hex
                                    } label: {
                                        Circle().fill(Color(hex: hex))
                                            .frame(width: 24, height: 24)
                                            .overlay(Circle().stroke(Color(hex: 0x1FA9DC),
                                                                     lineWidth: ui.newDrinkColorHex == hex ? 2.5 : 0))
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                        }
                        .padding(16)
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

                        Text("喝水羊驼 · iOS 自用版 v1.1\n数据只保存在这台手机上")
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
// MARK: - 杯子里的波浪液面

struct LiquidWave: View {
    let fillFraction: CGFloat
    let color: Color

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let h = size.height * min(max(fillFraction, 0), 1)
                guard h > 1 else { return }
                let amp: CGFloat = 3
                let waveLen: CGFloat = 36
                let phase = CGFloat(t * 2.2)
                var p = Path()
                p.move(to: CGPoint(x: 0, y: size.height))
                p.addLine(to: CGPoint(x: 0, y: size.height - h))
                var x: CGFloat = 0
                while x <= size.width {
                    let y = size.height - h + amp * sin((x + phase) / waveLen * .pi * 2)
                    p.addLine(to: CGPoint(x: x, y: y))
                    x += 3
                }
                p.addLine(to: CGPoint(x: size.width, y: size.height))
                p.closeSubpath()
                ctx.fill(p, with: .color(color))
            }
        }
    }
}
