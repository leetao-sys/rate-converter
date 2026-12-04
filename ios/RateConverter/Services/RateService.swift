import Foundation

enum RateServiceError: LocalizedError {
    case badResponse(String)
    case incomplete

    var errorDescription: String? {
        switch self {
        case .badResponse(let reason): return reason
        case .incomplete: return "汇率数据不完整"
        }
    }
}

/// 免费、无需 API Key 的汇率源；主源失败时依次尝试备用源。
/// 接口与桌面版 RateService.cs 相同。
enum RateService {

    private static let timeout: TimeInterval = 12

    static func fetch() async throws -> RateCache {
        var lastError: Error = RateServiceError.badResponse("未知错误")

        do {
            return try await fromExchangeRateAPI()
        } catch {
            lastError = error
        }

        let mirrors = [
            "https://latest.currency-api.pages.dev/v1/currencies/usd.min.json",
            "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.min.json"
        ]
        for url in mirrors {
            do {
                return try await fromCurrencyAPI(url)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // MARK: - 主源：open.er-api.com（ExchangeRate-API 开放接口，约 160 种货币）

    private static func fromExchangeRateAPI() async throws -> RateCache {
        let root = try await getJSON("https://open.er-api.com/v6/latest/USD")

        guard let result = root["result"] as? String, result == "success" else {
            throw RateServiceError.badResponse("ExchangeRate-API 返回失败")
        }
        guard let raw = root["rates"] as? [String: Any] else {
            throw RateServiceError.badResponse("ExchangeRate-API 缺少汇率表")
        }

        var rates: [String: Double] = [:]
        for (key, value) in raw {
            if let number = asDouble(value) {
                rates[key.uppercased()] = number
            }
        }

        let unix = asDouble(root["time_last_update_unix"]) ?? Date().timeIntervalSince1970
        return try finish(rates, updated: Date(timeIntervalSince1970: unix), source: "ExchangeRate-API")
    }

    // MARK: - 备用源：fawazahmed0/currency-api（混有加密货币，只保留已知法币）

    private static func fromCurrencyAPI(_ url: String) async throws -> RateCache {
        let root = try await getJSON(url)

        guard let raw = root["usd"] as? [String: Any] else {
            throw RateServiceError.badResponse("Currency-API 缺少汇率表")
        }

        var rates: [String: Double] = [:]
        for (key, value) in raw {
            let code = key.uppercased()
            guard CurrencyCatalog.isKnown(code), let number = asDouble(value) else { continue }
            rates[code] = number
        }

        var updated = Date()
        if let date = root["date"] as? String, let parsed = dayFormatter.date(from: date) {
            updated = parsed
        }
        return try finish(rates, updated: updated, source: "Currency-API")
    }

    // MARK: - 公共

    private static func finish(_ rates: [String: Double], updated: Date, source: String) throws -> RateCache {
        var rates = rates
        rates["USD"] = 1
        guard rates.count >= 10, rates["CNY"] != nil else {
            throw RateServiceError.incomplete
        }
        return RateCache(rates: rates, updated: updated, source: source, fetchedAt: Date())
    }

    private static func getJSON(_ urlString: String) async throws -> [String: Any] {
        guard let url = URL(string: urlString) else {
            throw RateServiceError.badResponse("无效的地址")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue("RateConverter/1.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw RateServiceError.badResponse("服务器返回 HTTP \(http.statusCode)")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RateServiceError.badResponse("返回内容无法解析")
        }
        return json
    }

    /// JSONSerialization 的数字可能是 NSNumber 或 String，统一转成 Double
    private static func asDouble(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber: return number.doubleValue
        case let text as String: return Double(text)
        default: return nil
        }
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}
