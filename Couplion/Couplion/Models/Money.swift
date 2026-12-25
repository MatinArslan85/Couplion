import Foundation

/// Money helpers. All amounts in the app are `Decimal` (never Double). Figures are user-entered only.
enum Money {
    /// Locale of the active app language (falls back to the device locale).
    static var locale: Locale {
        if let code = UserDefaults.standard.string(forKey: "appLanguage"), code != "system" { return Locale(identifier: code) }
        return .autoupdatingCurrent
    }

    /// Default currency from the device locale; never hardcoded. Falls back to the first common ISO code only if the locale has none.
    static var defaultCurrencyCode: String {
        Locale.current.currency?.identifier ?? Locale.commonISOCurrencyCodes.first ?? "XXX"
    }

    static var currencyCodes: [String] {
        var codes = Set(Locale.commonISOCurrencyCodes)
        codes.insert(defaultCurrencyCode)
        return codes.sorted()
    }

    static func currencyName(_ code: String) -> String {
        let name = locale.localizedString(forCurrencyCode: code) ?? code
        return "\(code) – \(name)"
    }

    /// Parses user input using the current locale; nil when not a valid number.
    static func parse(_ text: String) -> Decimal? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        return Decimal(string: t, locale: locale)
    }

    /// Fraction 0...1 (clamped) of `part` over `whole`, using Decimal arithmetic until the final conversion.
    static func fraction(_ part: Decimal, of whole: Decimal) -> Double {
        guard whole > 0 else { return 0 }
        let f = NSDecimalNumber(decimal: part / whole).doubleValue
        return min(max(f, 0), 1)
    }

    static func percent(_ part: Decimal, of whole: Decimal) -> Int {
        guard whole > 0 else { return 0 }
        return Int((NSDecimalNumber(decimal: part / whole * 100).doubleValue).rounded())
    }
}

extension Decimal {
    /// Rounded to 2 decimal places (numeric(14,2) on the server), so JSON carries no binary-float noise.
    var rounded2: Decimal {
        var v = self, r = Decimal()
        NSDecimalRound(&r, &v, 2, .plain)
        return r
    }
    func money(_ code: String) -> String {
        formatted(.currency(code: code).locale(Money.locale))
    }
    func signedMoney(_ code: String) -> String {
        formatted(.currency(code: code).sign(strategy: .always()).locale(Money.locale))
    }
}

extension SessionStore {
    /// Display name for a member from the current user's point of view.
    func memberName(_ m: CoupleMember) -> String {
        m == .me ? L("You") : (partnerName ?? L("Your partner"))
    }
}

extension Date {
    /// Date formatting that follows the active app language.
    func appFormatted(date: Date.FormatStyle.DateStyle = .abbreviated, time: Date.FormatStyle.TimeStyle = .omitted) -> String {
        formatted(Date.FormatStyle(date: date, time: time).locale(Money.locale))
    }
    func appFormatted(_ style: Date.FormatStyle) -> String {
        formatted(style.locale(Money.locale))
    }
}
