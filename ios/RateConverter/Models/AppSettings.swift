import Foundation

/// 用户设置（对应桌面版 AppSettings，去掉与窗口相关的字段）
struct AppSettings: Codable {
    var currencies: [String]
    var baseCode: String
    var baseText: String

    init(
        currencies: [String] = CurrencyCatalog.defaults,
        baseCode: String = "CNY",
        baseText: String = "100"
    ) {
        self.currencies = currencies
        self.baseCode = baseCode
        self.baseText = baseText
    }
}

/// 汇率缓存，全部以 1 USD 为基准
struct RateCache: Codable {
    var rates: [String: Double]
    /// 数据源自己标注的更新时刻（日更接口一般是 UTC 零点，即北京时间早上 8 点）
    var updated: Date
    var source: String
    /// 本机上次成功拉取的时刻；旧缓存没有这个字段，所以是可选的
    var fetchedAt: Date?

    /// 数据已经放了多久
    var age: TimeInterval {
        Date().timeIntervalSince(updated)
    }
}
