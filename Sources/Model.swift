import SwiftUI
import Combine
import UIKit
import UserNotifications
import CoreMotion

// MARK: - Color helper

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0,
                  opacity: alpha)
    }
}

// MARK: - Drink catalog

struct DrinkType: Identifiable, Equatable {
    enum IconKind { case glass, cup, mug, bottle, can, llama }
    let id: String
    let name: String
    let en: String
    let colorHex: UInt32
    let icon: IconKind
    var color: Color { Color(hex: colorHex) }
}

enum DrinkCatalog {
    static let all: [DrinkType] = [
        DrinkType(id: "llama", name: "羊驼特调", en: "LLAMA LLAMA", colorHex: 0xF48FB1, icon: .llama),
        DrinkType(id: "water", name: "水", en: "WATER", colorHex: 0x35B6E8, icon: .glass),
        DrinkType(id: "greentea", name: "绿茶", en: "GREEN TEA", colorHex: 0x8BC34A, icon: .cup),
        DrinkType(id: "coffee", name: "咖啡", en: "COFFEE", colorHex: 0x7A5340, icon: .cup),
        DrinkType(id: "juice", name: "果汁", en: "JUICE", colorHex: 0xFFA726, icon: .glass),
        DrinkType(id: "milk", name: "牛奶", en: "MILK", colorHex: 0x9FB4C7, icon: .glass),
        DrinkType(id: "soda", name: "汽水", en: "SODA", colorHex: 0xE5484D, icon: .can),
        DrinkType(id: "milktea", name: "奶茶", en: "MILK TEA", colorHex: 0xD7A06A, icon: .cup),
        DrinkType(id: "coconut", name: "椰子水", en: "COCONUT", colorHex: 0x2EC4B6, icon: .bottle),
        DrinkType(id: "tea", name: "茶", en: "TEA", colorHex: 0xC98A3D, icon: .mug)
    ]

    static func type(_ id: String) -> DrinkType {
        all.first(where: { $0.id == id }) ?? all[1]
    }
}

// MARK: - Persistence models

struct DrinkEntry: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var drinkId: String
    var ml: Int
    var time: Date
}

struct CustomDrink: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var colorHex: UInt32
}

struct Settings: Codable, Equatable {
    var goal: Int = 2000
    var interval: Int = 30          // 提醒间隔（分钟）
    var activeStart: Int = 8        // 提醒开始（小时）
    var activeEnd: Int = 22         // 提醒结束（小时）
    var pausedUntil: Date? = nil
    var defaultMl: Int = 250
    var drinkUsualMl: [String: Int] = [:]   // 每种饮品的常用量（用户调好后记住）
    var customDrinks: [CustomDrink] = []    // 用户自定义饮品
    var weightKg: Int = 0                   // 体重（0 = 未设置，用于建议目标）
    var defaultDrinkId: String = "water"
    var skin: String = "default"

    enum CodingKeys: String, CodingKey {
        case goal, interval, activeStart, activeEnd, pausedUntil, defaultMl, drinkUsualMl, customDrinks, weightKg, defaultDrinkId, skin
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        goal = try c.decodeIfPresent(Int.self, forKey: .goal) ?? 2000
        interval = try c.decodeIfPresent(Int.self, forKey: .interval) ?? 30
        activeStart = try c.decodeIfPresent(Int.self, forKey: .activeStart) ?? 8
        activeEnd = try c.decodeIfPresent(Int.self, forKey: .activeEnd) ?? 22
        pausedUntil = try c.decodeIfPresent(Date.self, forKey: .pausedUntil)
        defaultMl = try c.decodeIfPresent(Int.self, forKey: .defaultMl) ?? 250
        drinkUsualMl = try c.decodeIfPresent([String: Int].self, forKey: .drinkUsualMl) ?? [:]
        customDrinks = try c.decodeIfPresent([CustomDrink].self, forKey: .customDrinks) ?? []
        weightKg = try c.decodeIfPresent(Int.self, forKey: .weightKg) ?? 0
        defaultDrinkId = try c.decodeIfPresent(String.self, forKey: .defaultDrinkId) ?? "water"
        skin = try c.decodeIfPresent(String.self, forKey: .skin) ?? "default"
    }
}

struct StoreData: Codable {
    var days: [String: [DrinkEntry]] = [:]
    var settings: Settings = Settings()
    var recentMl: [Int] = []

    enum CodingKeys: String, CodingKey {
        case days, settings, recentMl
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent([String: [DrinkEntry]].self, forKey: .days) ?? [:]
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        recentMl = try c.decodeIfPresent([Int].self, forKey: .recentMl) ?? []
    }
}

// MARK: - App model

final class AppModel: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = AppModel()

    @Published var store: StoreData = StoreData() {
        didSet { save() }
    }
    @Published var notificationsAllowed = false
    @Published var celebrate = false
    @Published var toastText: String?
    @Published var lastDrinkAt: Date?
    @Published var lastGoalAt: Date?
    @Published var reminderPopup: String?

    private(set) var appStart = Date()
    private var lastReminder: Date?
    private var snoozeUntil: Date?
    private var tickTimer: Timer?
    private var toastWork: DispatchWorkItem?
    private var celebrateWork: DispatchWorkItem?
    private var popupWork: DispatchWorkItem?

    private let motion = CMMotionManager()
    private var lastShake = Date()

    let quickDrinkIds = ["llama", "water", "greentea", "coffee", "juice"]

    let reminderMessages = [
        "咕嘟咕嘟～羊驼提醒你该喝水啦！",
        "嗓子干干的吧？来一杯水润润～",
        "别只顾着忙，先喝口水再继续～",
        "你的小羊驼在等你喂它喝水哦～",
        "喝水时间到！今天也要水灵灵的",
        "起来动一动，顺便喝杯水吧～",
        "羊驼说：一口闷了这杯水！"
    ]

    // MARK: Files

    private var dataDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("DrinkAlpaca", isDirectory: true)
    }

    private var dataFile: URL {
        dataDir.appendingPathComponent("data.json")
    }

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private override init() {
        super.init()
        load()
        let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        tickTimer = t
        startMotion()
    }

    // MARK: Lifecycle

    func onAppear() {
        UNUserNotificationCenter.current().delegate = self
        registerNotificationActions()
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] s in
            DispatchQueue.main.async {
                self?.notificationsAllowed = (s.authorizationStatus == .authorized || s.authorizationStatus == .provisional)
            }
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.notificationsAllowed = granted
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.tick()
        }
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            scheduleBackgroundNotification()
        case .active:
            cancelScheduledReminder()
        default:
            break
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    // 通知上的快捷按钮：不打开 App 也能记一杯 / 推迟提醒
    private func registerNotificationActions() {
        let drinkAction = UNNotificationAction(identifier: "DRINK_USUAL",
                                               title: "记一杯水",
                                               options: [])
        let snoozeAction = UNNotificationAction(identifier: "SNOOZE_30",
                                                title: "30 分钟后再提醒",
                                                options: [])
        let category = UNNotificationCategory(identifier: "DRINK_REMINDER",
                                              actions: [drinkAction, snoozeAction],
                                              intentIdentifiers: [],
                                              options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        switch response.actionIdentifier {
        case "DRINK_USUAL":
            DispatchQueue.main.async {
                self.add(drinkId: "water", ml: self.usualMl(for: "water"))
            }
        case "SNOOZE_30":
            let content = UNMutableNotificationContent()
            content.title = "🦙 喝水羊驼"
            content.body = reminderBody()
            content.sound = .default
            content.categoryIdentifier = "DRINK_REMINDER"
            let trig = UNTimeIntervalNotificationTrigger(timeInterval: 30 * 60, repeats: false)
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "drink.snooze", content: content, trigger: trig))
        default:
            break
        }
        completionHandler()
    }

    // MARK: Basic queries

    func dayKey(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    func entries(for date: Date) -> [DrinkEntry] {
        store.days[dayKey(date)] ?? []
    }

    func total(for date: Date) -> Int {
        entries(for: date).reduce(0) { $0 + $1.ml }
    }

    var todayEntries: [DrinkEntry] {
        entries(for: Date())
    }

    var totalToday: Int {
        total(for: Date())
    }

    var goal: Int {
        max(store.settings.goal, 1)
    }

    var remainingToday: Int {
        max(0, goal - totalToday)
    }

    var percentToday: Int {
        min(100, totalToday * 100 / goal)
    }

    var streakDays: Int {
        // 连续达标天数；每个自然月有一次「冻结」机会，偶尔漏一天不清零
        let cal = Calendar.current
        var day = Date()
        if total(for: day) < goal {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var count = 0
        var freezeUsedMonths = Set<String>()
        for _ in 0..<365 {
            if total(for: day) >= goal {
                count += 1
            } else {
                let monthKey = String(dayKey(day).prefix(7))
                if count > 0 && !freezeUsedMonths.contains(monthKey) {
                    freezeUsedMonths.insert(monthKey)
                } else {
                    break
                }
            }
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    func achievedDaysInLastWeek() -> Int {
        let cal = Calendar.current
        var count = 0
        for i in 0..<7 {
            if let d = cal.date(byAdding: .day, value: -i, to: Date()), total(for: d) >= goal {
                count += 1
            }
        }
        return count
    }

    // MARK: 全部饮品（含自定义）

    var allDrinks: [DrinkType] {
        DrinkCatalog.all + store.settings.customDrinks.map {
            DrinkType(id: $0.id, name: $0.name, en: "CUSTOM", colorHex: $0.colorHex, icon: .glass)
        }
    }

    func drinkType(_ id: String) -> DrinkType {
        allDrinks.first(where: { $0.id == id }) ?? DrinkCatalog.type(id)
    }

    /// 底部饮品排序：喝得越多的越靠前，没喝过的保持原顺序
    func orderedDrinks() -> [DrinkType] {
        var counts: [String: Int] = [:]
        for entries in store.days.values {
            for e in entries { counts[e.drinkId, default: 0] += 1 }
        }
        return allDrinks.enumerated()
            .sorted { a, b in
                let ca = counts[a.element.id] ?? 0
                let cb = counts[b.element.id] ?? 0
                return ca != cb ? ca > cb : a.offset < b.offset
            }
            .map { $0.element }
    }

    func addCustomDrink(name: String, colorHex: UInt32) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let drink = CustomDrink(id: "custom_\(UUID().uuidString.prefix(8))", name: trimmed, colorHex: colorHex)
        store.settings.customDrinks.append(drink)
        showToast("已添加「\(trimmed)」")
    }

    func deleteCustomDrink(_ id: String) {
        store.settings.customDrinks.removeAll { $0.id == id }
    }

    /// 按体重建议的每日目标（约 30ml/kg，取整到 50）
    var suggestedGoal: Int? {
        let w = store.settings.weightKg
        guard w > 0 else { return nil }
        return Int((Double(w) * 30 / 50).rounded()) * 50
    }

    // MARK: 每种饮品的常用量

    private let builtInUsualMl: [String: Int] = [
        "llama": 250, "water": 250, "greentea": 300, "coffee": 200, "juice": 250,
        "milk": 250, "soda": 330, "milktea": 500, "coconut": 330, "tea": 300
    ]

    /// 某种饮品的常用量：用户调过的优先，其次内置值，最后全局默认
    func usualMl(for drinkId: String) -> Int {
        store.settings.drinkUsualMl[drinkId] ?? builtInUsualMl[drinkId] ?? store.settings.defaultMl
    }

    func setUsualMl(_ ml: Int, for drinkId: String) {
        store.settings.drinkUsualMl[drinkId] = min(1000, max(50, ml))
    }

    // MARK: Mutations

    func add(drinkId: String, ml: Int, at date: Date = Date()) {
        guard ml > 0 else { return }
        let key = dayKey(date)
        let isToday = Calendar.current.isDateInToday(date)
        let before = totalToday
        var arr = store.days[key] ?? []
        arr.append(DrinkEntry(drinkId: drinkId, ml: ml, time: date))
        arr.sort { $0.time < $1.time }
        store.days[key] = arr
        // 记一杯的同时，把这个量记为该饮品的常用量（下次长按就记这个量）
        store.settings.drinkUsualMl[drinkId] = min(1000, max(50, ml))
        recordRecent(ml)
        pruneOldDays()
        let name = drinkType(drinkId).name
        if isToday {
            lastReminder = nil
            snoozeUntil = nil
            reminderPopup = nil
            lastDrinkAt = Date()
            if before < goal && totalToday >= goal {
                lastGoalAt = Date()
                triggerCelebration()
            } else {
                showToast("已记录 · \(name) +\(ml) ml")
            }
        } else {
            showToast("已补记 · \(name) +\(ml) ml")
        }
    }

    /// 编辑一条已记录（改饮品 / 量 / 时间，跨天移动也可以）
    func updateEntry(_ entry: DrinkEntry, drinkId: String, ml: Int, time: Date) {
        for key in Array(store.days.keys) {
            store.days[key]?.removeAll { $0.id == entry.id }
        }
        var updated = entry
        updated.drinkId = drinkId
        updated.ml = min(1000, max(50, ml))
        updated.time = time
        let key = dayKey(time)
        var arr = store.days[key] ?? []
        arr.append(updated)
        arr.sort { $0.time < $1.time }
        store.days[key] = arr
        store.settings.drinkUsualMl[drinkId] = updated.ml
        showToast("已保存修改")
    }

    func deleteEntry(_ id: UUID, date: Date = Date()) {
        let key = dayKey(date)
        guard var arr = store.days[key] else { return }
        arr.removeAll { $0.id == id }
        store.days[key] = arr
    }

    /// 撤销今天最后一杯（摇一摇 / 撤销按钮共用）
    func undoLast() {
        guard var arr = store.days[dayKey(Date())], let last = arr.last else {
            showToast("今天还没有记录可以撤销")
            return
        }
        arr.removeLast()
        store.days[dayKey(Date())] = arr
        lastDrinkAt = arr.last?.time
        let name = drinkType(last.drinkId).name
        showToast("已撤销 · \(name) -\(last.ml) ml")
    }

    private func recordRecent(_ ml: Int) {
        var list = store.recentMl
        list.removeAll { $0 == ml }
        list.insert(ml, at: 0)
        while list.count > 6 { list.removeLast() }
        store.recentMl = list
    }

    // MARK: - 摇一摇撤销

    private func startMotion() {
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 0.1
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let a = data?.acceleration else { return }
            let mag = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
            if mag - 1.0 > 1.25 {
                let now = Date()
                if now.timeIntervalSince(self.lastShake) > 1.5 {
                    self.lastShake = now
                    self.undoLast()
                }
            }
        }
    }

    func clearToday() {
        store.days.removeValue(forKey: dayKey(Date()))
    }

    private func pruneOldDays() {
        let cal = Calendar.current
        guard let cutoff = cal.date(byAdding: .day, value: -60, to: Date()) else { return }
        let cutoffKey = dayKey(cutoff)
        for key in store.days.keys where key < cutoffKey {
            store.days.removeValue(forKey: key)
        }
    }

    // MARK: Reminders

    func resetReminderClock() {
        lastReminder = Date()
    }

    func snooze(minutes: Int) {
        snoozeUntil = Date().addingTimeInterval(Double(minutes) * 60)
        reminderPopup = nil
        showToast("好的，\(minutes) 分钟后再叫你")
    }

    func dismissReminderPopup() {
        popupWork?.cancel()
        reminderPopup = nil
    }

    func drinkDefaultFromReminder() {
        reminderPopup = nil
        add(drinkId: store.settings.defaultDrinkId, ml: usualMl(for: store.settings.defaultDrinkId))
    }

    func monthTotal() -> Int {
        let prefix = currentMonthPrefix()
        return store.days
            .filter { $0.key.hasPrefix(prefix) }
            .reduce(0) { $0 + $1.value.reduce(0) { $0 + $1.ml } }
    }

    func monthAchievedDays() -> Int {
        let prefix = currentMonthPrefix()
        return store.days
            .filter { $0.key.hasPrefix(prefix) && $0.value.reduce(0) { $0 + $1.ml } >= goal }
            .count
    }

    // MARK: - 统计 / 皮肤

    var allEntries: [DrinkEntry] {
        store.days.values.flatMap { $0 }
    }

    var totalDrinks: Int {
        allEntries.count
    }

    var varietyCount: Int {
        Set(allEntries.map { $0.drinkId }).count
    }

    var recentMl: [Int] {
        store.recentMl
    }

    var skinDef: SkinDef {
        SkinDef.all.first(where: { $0.id == store.settings.skin }) ?? SkinDef.all[0]
    }

    func isUnlocked(_ skin: SkinDef) -> Bool {
        skin.isUnlocked(streak: streakDays, totalDrinks: totalDrinks, variety: varietyCount)
    }

    func selectSkin(_ id: String) {
        guard let skin = SkinDef.all.first(where: { $0.id == id }),
              isUnlocked(skin) else { return }
        store.settings.skin = id
        showToast("已换上 \(skin.name)")
    }

    private func currentMonthPrefix() -> String {
        let key = dayKey(Date())
        return String(key.prefix(7))
    }

    func pause(minutes: Int) {
        store.settings.pausedUntil = Date().addingTimeInterval(Double(minutes) * 60)
        snoozeUntil = nil
        reminderPopup = nil
        cancelScheduledReminder()
    }

    func resumeReminders() {
        store.settings.pausedUntil = nil
        lastReminder = Date()
    }

    private func isQuietHour(_ date: Date) -> Bool {
        let h = Calendar.current.component(.hour, from: date)
        let s = store.settings.activeStart
        let e = store.settings.activeEnd
        if e <= s { return false }
        return h < s || h >= e
    }

    func tick() {
        let now = Date()

        if let pu = store.settings.pausedUntil {
            if now < pu { return }
            store.settings.pausedUntil = nil
        }

        if let su = snoozeUntil {
            if now < su { return }
            snoozeUntil = nil
            lastReminder = now
            fireReminder()
            return
        }

        if isQuietHour(now) { return }
        if totalToday >= goal { return }

        let lastEntry = todayEntries.last?.time ?? .distantPast
        let base = max(lastEntry, max(lastReminder ?? .distantPast, appStart))
        if now.timeIntervalSince(base) >= Double(store.settings.interval) * 60 {
            lastReminder = now
            fireReminder()
        }
    }

    private func reminderBody() -> String {
        let msg = reminderMessages.randomElement() ?? "该喝水啦！"
        return "\(msg) 今天已喝 \(totalToday) ml，还差 \(remainingToday) ml～"
    }

    private func fireReminder() {
        let msg = reminderMessages.randomElement() ?? "该喝水啦！"
        reminderPopup = msg
        popupWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.reminderPopup = nil
        }
        popupWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: work)

        if notificationsAllowed {
            let content = UNMutableNotificationContent()
            content.title = "🦙 喝水羊驼"
            content.body = reminderBody()
            content.sound = .default
            content.categoryIdentifier = "DRINK_REMINDER"
            // 前台由 in-app 卡片展示，不重复弹系统横幅
            if UIApplication.shared.applicationState == .background {
                UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            }
        }
    }

    func sendTestReminder() {
        fireReminder()
        showToast("已发送提醒")
    }

    func scheduleBackgroundNotification() {
        cancelScheduledReminder()
        let now = Date()
        if let pu = store.settings.pausedUntil, now < pu { return }
        if isQuietHour(now) || totalToday >= goal { return }
        let lastEntry = todayEntries.last?.time ?? .distantPast
        let base = max(lastEntry, appStart)
        let interval = Double(max(1, store.settings.interval)) * 60
        let delay = max(20, interval - now.timeIntervalSince(base))
        let content = UNMutableNotificationContent()
        content.title = "🦙 喝水羊驼"
        content.body = reminderBody()
        content.sound = .default
        content.categoryIdentifier = "DRINK_REMINDER"
        let trig = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "drink.next", content: content, trigger: trig))
    }

    func cancelScheduledReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["drink.next"])
    }

    func enableNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.notificationsAllowed = granted
                if granted {
                    self?.showToast("通知已开启")
                } else {
                    self?.showToast("未授权：请在系统设置里允许通知")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        self?.openNotificationSettings()
                    }
                }
            }
        }
    }

    func openNotificationSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: Toast / celebration

    func showToast(_ text: String) {
        toastText = text
        toastWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.toastText = nil
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    private func triggerCelebration() {
        celebrate = true
        celebrateWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.celebrate = false
        }
        celebrateWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    func dismissCelebration() {
        celebrateWork?.cancel()
        celebrate = false
    }

    // MARK: Persistence

    private func load() {
        do {
            let data = try Data(contentsOf: dataFile)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            store = try decoder.decode(StoreData.self, from: data)
        } catch {
            store = StoreData()
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(store)
            try data.write(to: dataFile, options: .atomic)
        } catch {
            // 静默失败：下次修改会再次尝试
        }
    }
}
