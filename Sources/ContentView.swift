import SwiftUI

final class HomeUI: ObservableObject {
    @Published var pickerDrink: DrinkType?
    @Published var showHistory = false
    @Published var showSettings = false
    @Published var showRemaining = false
    @Published var pokeAt: Date?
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
            Color.white
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 22)
                    .padding(.top, 8)

                header
                    .padding(.top, 10)

                llamaArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 18)
                    .padding(.top, 4)

                Spacer(minLength: 0)

                quickRow
                    .padding(.horizontal, 8)

                banner
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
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

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                    ui.showHistory = true
                }
            } label: {
                HStack(spacing: 4) {
                    Text("🔥").font(.system(size: 12))
                    Text("\(model.streakDays) 天")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color(hex: 0x3CB7E3)))
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                    ui.showSettings = true
                }
            } label: {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: 0x8A9099))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color(hex: 0xF1F3F5)))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Header amount

    private var header: some View {
        VStack(spacing: 6) {
            Text(ui.showRemaining ? "\(model.remainingToday)ml" : "\(model.totalToday)ml")
                .font(.system(size: 46, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x1FA9DC))
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.totalToday)
            Text(subtitleText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: 0x8A929D))
        }
    }

    private var subtitleText: String {
        if model.totalToday >= model.goal {
            return "🎉 今日目标已达成 · 已喝 \(model.totalToday) ml"
        }
        if model.totalToday == 0 {
            return "点下方饮品，记录第一杯水 💧"
        }
        if ui.showRemaining {
            return "剩余目标 · 已完成 \(model.percentToday)%"
        }
        return "已完成 \(model.percentToday)% · 还差 \(model.remainingToday) ml"
    }

    // MARK: Llama

    private var llamaArea: some View {
        LlamaView(entries: model.todayEntries,
                  goal: model.goal,
                  lastDrinkAt: model.lastDrinkAt,
                  lastGoalAt: model.lastGoalAt,
                  pokeAt: ui.pokeAt,
                  skin: model.skinDef)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapGesture {
                ui.pokeAt = Date()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    ui.showRemaining.toggle()
                }
            }
    }

    // MARK: Quick drinks

    private var quickRow: some View {
        HStack(spacing: 0) {
            ForEach(model.quickDrinkIds, id: \.self) { id in
                let t = DrinkCatalog.type(id)
                Button {
                    openPicker(t)
                } label: {
                    VStack(spacing: 6) {
                        DrinksIconView(type: t, size: 42)
                        Text(t.name)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Color(hex: 0x8A929D))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func openPicker(_ t: DrinkType) {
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
                    .font(.system(size: 20))
                VStack(alignment: .leading, spacing: 2) {
                    Text(bannerTitle)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(hex: 0x16534A))
                    Text("本周达标 \(model.achievedDaysInLastWeek()) 天 · 点此查看记录")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(Color(hex: 0x3E8F80))
                }
                Spacer()
                VStack(spacing: 0) {
                    Text(weekdayFormatter.string(from: Date()))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Color(hex: 0x3E8F80))
                    Text(dayNumFormatter.string(from: Date()))
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0x16534A))
                }
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.75)))
            }
            .padding(.horizontal, 14)
            .frame(height: 62)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0xCFF5E7)))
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
                    .frame(width: 260, height: 300)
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
