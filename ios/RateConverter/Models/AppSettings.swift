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
    var updated: Date
    var source: String
}
