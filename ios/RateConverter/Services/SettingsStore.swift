import Foundation

/// 设置与汇率缓存的持久化，对应桌面版的 Store.cs。
/// 桌面版写入 %APPDATA%\RateConverter；iOS 上改用 UserDefaults 里的 JSON。
enum SettingsStore {
    private static let settingsKey = "RateConverter.settings.v1"
    private static let ratesKey = "RateConverter.rates.v1"

    static func loadSettings() -> AppSettings {
        guard
            let data = UserDefaults.standard.data(forKey: settingsKey),
            let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        else {
            return AppSettings()
        }
        return decoded
    }

    static func saveSettings(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: settingsKey)
    }

    static func loadRates() -> RateCache? {
        guard
            let data = UserDefaults.standard.data(forKey: ratesKey),
            let decoded = try? JSONDecoder().decode(RateCache.self, from: data),
            !decoded.rates.isEmpty
        else {
            return nil
        }
        return decoded
    }

    static func saveRates(_ cache: RateCache) {
        guard let data = try? JSONEncoder().encode(cache) else { return }
        UserDefaults.standard.set(data, forKey: ratesKey)
    }
}
