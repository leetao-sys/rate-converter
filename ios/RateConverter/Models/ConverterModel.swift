import Foundation
import SwiftUI

/// 一行货币的状态
struct CurrencyRow: Identifiable {
    let id = UUID()
    let code: String
    var text: String = ""
    var rateText: String = ""
}

enum StatusTone {
    case normal, warn, error
}

/// 界面状态与换算逻辑，对应桌面版 MainWindow.xaml.cs 中的非 UI 部分。
/// 同步方法只在主线程调用；异步方法标记 @MainActor，保证 @Published 的更新在主线程上。
final class ConverterModel: ObservableObject {

    @Published private(set) var rows: [CurrencyRow] = []
    @Published private(set) var statusText: String = ""
    @Published private(set) var statusTone: StatusTone = .normal
    @Published private(set) var isFetching = false
    @Published var isEditing = false

    /// 当前获得焦点（也就是正在输入）的行
    var focusedID: UUID?

    private var settings: AppSettings
    private var cache: RateCache?
    private var lastError: String?

    init() {
        var loaded = SettingsStore.loadSettings()
        if loaded.currencies.isEmpty {
            loaded.currencies = CurrencyCatalog.defaults
        }
        if loaded.baseCode.isEmpty || !loaded.currencies.contains(loaded.baseCode) {
            loaded.baseCode = loaded.currencies[0]
            loaded.baseText = "100"
        }
        settings = loaded
        cache = SettingsStore.loadRates()

        rows = loaded.currencies.map { CurrencyRow(code: $0) }
        if let index = rows.firstIndex(where: { $0.code == loaded.baseCode }) {
            rows[index].text = loaded.baseText
            recalc(from: index)
        }
        updateRateTexts()
        updateStatus()
    }

    // MARK: - 启动与刷新

    @MainActor func bootstrap() async {
        // 启动时先显示缓存，再拉取最新汇率。
        // 刚启动时网络常常还没就绪，失败后自动再试两次，不必手动点刷新。
        await refresh()
        var attempt = 0
        while cache == nil, attempt < 2, !Task.isCancelled {
            attempt += 1
            try? await Task.sleep(nanoseconds: UInt64(attempt) * 4_000_000_000)
            await refresh()
        }
    }

    /// 回到前台时是否值得再拉一次
    var shouldRefreshOnActivate: Bool {
        if isFetching { return false }
        guard let cache else { return true }
        if lastError != nil { return true }
        return cache.age > 6 * 3600
    }

    @MainActor func runAutoRefresh() async {
        while !Task.isCancelled {
            // 免费数据源每天更新，每 30 分钟检查一次足够及时
            try? await Task.sleep(nanoseconds: 30 * 60 * 1_000_000_000)
            if Task.isCancelled { break }
            await refresh()
        }
    }

    @MainActor func refresh() async {
        guard !isFetching else { return }
        isFetching = true
        updateStatus()
        do {
            let fresh = try await RateService.fetch()
            cache = fresh
            lastError = nil
            SettingsStore.saveRates(fresh)
        } catch {
            lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isFetching = false
        recalcFromActive()
        updateRateTexts()
        updateStatus()
    }

    // MARK: - 编辑

    /// 用户修改某一行的金额：以这一行为准重算其他所有行
    func setAmount(_ text: String, for id: UUID) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].text = text
        settings.baseCode = rows[index].code
        settings.baseText = text
        recalc(from: index)
        persistSettings()
    }

    func add(_ code: String) {
        guard !rows.contains(where: { $0.code == code }) else { return }
        rows.append(CurrencyRow(code: code))
        settings.currencies.append(code)
        recalcFromActive()
        updateRateTexts()
        persistSettings()
    }

    func remove(_ id: UUID) {
        guard rows.count > 1, let index = rows.firstIndex(where: { $0.id == id }) else { return }
        let removed = rows.remove(at: index)
        settings.currencies.removeAll { $0 == removed.code }
        if settings.baseCode == removed.code, let first = rows.first {
            settings.baseCode = first.code
            settings.baseText = first.text
        }
        persistSettings()
        updateRateTexts()
    }

    func commit(_ id: UUID) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        let text = rows[index].text
        // 输入的表达式（如 100*3）在结束时替换成计算结果
        if Calc.isExpression(text), let value = Calc.evaluate(text) {
            rows[index].text = Calc.formatExact(value)
            recalc(from: index)
            settings.baseText = rows[index].text
            persistSettings()
        }
    }

    func clear(_ id: UUID) {
        setAmount("", for: id)
    }

    /// 键盘工具条插入运算符：连续的运算符只保留最后一个
    func append(_ piece: String, to id: UUID) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        var current = rows[index].text
        let operators = Set("+-*/")
        if let last = current.last, operators.contains(last),
           let first = piece.first, operators.contains(first) {
            current.removeLast()
        }
        setAmount(current + piece, for: id)
    }

    /// 「添加货币」里可选的列表：优先用在线汇率表里出现的货币
    var availableCurrencies: [String] {
        let existing = Set(rows.map { $0.code })
        let pool = cache.map { Array($0.rates.keys) } ?? CurrencyCatalog.ordered
        let orderIndex = Dictionary(
            uniqueKeysWithValues: CurrencyCatalog.ordered.enumerated().map { ($1, $0) }
        )
        return pool
            .filter { !existing.contains($0) }
            .sorted { lhs, rhs in
                let l = orderIndex[lhs] ?? Int.max
                let r = orderIndex[rhs] ?? Int.max
                return l == r ? lhs < rhs : l < r
            }
    }

    var canRemove: Bool { rows.count > 1 }

    // MARK: - 换算

    private func convert(_ amount: Double, from: String, to: String) -> Double? {
        if from == to { return amount }
        guard
            let rates = cache?.rates,
            let fromRate = rates[from],
            let toRate = rates[to],
            fromRate > 0
        else {
            return nil
        }
        return amount / fromRate * toRate
    }

    private func recalcFromActive() {
        let id = focusedID ?? rows.first(where: { $0.code == settings.baseCode })?.id
        if let id, let index = rows.firstIndex(where: { $0.id == id }) {
            recalc(from: index)
        }
    }

    /// 以 sourceIndex 这一行的数值为准，重算其他所有行
    private func recalc(from sourceIndex: Int) {
        guard rows.indices.contains(sourceIndex) else { return }
        let source = rows[sourceIndex]
        let normalized = Calc.normalize(source.text)
        let isEmpty = normalized.isEmpty
        let value = Calc.evaluate(source.text)

        // 输入到一半（如「12+」）时保持其他行原样
        if !isEmpty && value == nil { return }

        if isEmpty {
            for index in rows.indices where index != sourceIndex {
                rows[index].text = ""
            }
            return
        }

        guard let value else { return }

        for index in rows.indices where index != sourceIndex {
            if let converted = convert(value, from: source.code, to: rows[index].code) {
                rows[index].text = Calc.format(converted, code: rows[index].code)
            } else {
                rows[index].text = "—"
            }
        }
    }

    /// 每张卡片下面那行「1 CNY = 0.1498 USD」
    private func updateRateTexts() {
        for index in rows.indices {
            let code = rows[index].code
            let reference = (code == "CNY") ? "USD" : "CNY"
            if let rate = convert(1, from: code, to: reference) {
                rows[index].rateText = "1 \(code) = \(Calc.formatRate(rate)) \(reference)"
            } else {
                rows[index].rateText = "1 \(code) = — \(reference)"
            }
        }
    }

    // MARK: - 状态栏

    private func updateStatus() {
        if isFetching {
            statusText = "正在获取最新汇率…"
            statusTone = .normal
            return
        }
        guard let cache else {
            statusText = "无法获取汇率，请检查网络后点右上角刷新"
            statusTone = .error
            return
        }
        let dataTime = Self.dayFormatter.string(from: cache.updated)
        if lastError != nil {
            statusText = "联网失败，使用缓存汇率（数据更新于 \(dataTime)）"
            statusTone = .warn
            return
        }
        // 日更数据源超过 2 天没更新时提醒，避免一直拿旧价换算
        if cache.age > 48 * 3600 {
            statusText = "数据停在 \(dataTime) · 已 \(Int(cache.age / 86_400)) 天未更新"
            statusTone = .warn
            return
        }
        statusText = "汇率更新于 \(dataTime) · 来源 \(cache.source)"
        statusTone = .normal
    }

    /// 供状态栏长按查看的详细信息
    var statusDetail: String {
        var lines = [statusText]
        if let lastError { lines.append("错误：\(lastError)") }
        if let cache {
            lines.append("数据更新时间：\(Self.dayFormatter.string(from: cache.updated))（数据源标注）")
            if let fetched = cache.fetchedAt {
                lines.append("上次成功刷新：\(Self.dayFormatter.string(from: fetched))")
            }
            lines.append("来源：\(cache.source) · \(cache.rates.count) 种货币")
        }
        lines.append("数据源每日更新一次；断网时继续用上次缓存换算")
        return lines.joined(separator: "\n")
    }

    // MARK: - 保存

    private func persistSettings() {
        settings.currencies = rows.map { $0.code }
        SettingsStore.saveSettings(settings)
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}
