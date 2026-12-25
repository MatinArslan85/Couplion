import SwiftUI
import Observation
import ObjectiveC

/// Languages the UI is translated into. `system` follows the device language (falls back to English).
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, az, en, ru, tr, de, fr, es
    var id: String { rawValue }

    /// Shown in its own language so it is recognisable whatever the current UI language is.
    var nativeName: String {
        switch self {
        case .system: String(localized: "System default")
        case .az: "Azərbaycanca"
        case .en: "English"
        case .ru: "Русский"
        case .tr: "Türkçe"
        case .de: "Deutsch"
        case .fr: "Français"
        case .es: "Español"
        }
    }

    /// Resolved bundle language code (nil = let the system decide).
    var code: String? { self == .system ? nil : rawValue }
}

/// Overrides `Bundle.main` string lookup so `Text(LocalizedStringKey)`, `String(localized:)` and
/// `NSLocalizedString` follow the in-app language immediately, without relaunching.
nonisolated private final class LanguageBundle: Bundle, @unchecked Sendable {
    nonisolated(unsafe) static var override: Bundle?
    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        if let b = Self.override { return b.localizedString(forKey: key, value: value, table: tableName) }
        return super.localizedString(forKey: key, value: value, table: tableName)
    }
}

extension Bundle {
    static func applyAppLanguage(_ code: String?) {
        if object_getClass(Bundle.main) !== LanguageBundle.self { object_setClass(Bundle.main, LanguageBundle.self) }
        if let code, let path = Bundle.main.path(forResource: code, ofType: "lproj") {
            LanguageBundle.override = Bundle(path: path)
        } else {
            LanguageBundle.override = nil
        }
    }
}

@Observable
final class LanguageStore {
    private static let key = "appLanguage"

    var selection: AppLanguage {
        didSet {
            UserDefaults.standard.set(selection.rawValue, forKey: Self.key)
            Bundle.applyAppLanguage(selection.code)
        }
    }

    /// Locale for dates, numbers and `Text` formatting; matches the chosen language.
    var locale: Locale { selection.code.map(Locale.init(identifier:)) ?? .autoupdatingCurrent }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:)) ?? .system
        selection = saved
        Bundle.applyAppLanguage(saved.code)
    }
}

struct LanguageSettingsView: View {
    @Environment(LanguageStore.self) private var language

    var body: some View {
        List {
            Section {
                ForEach(AppLanguage.allCases) { lang in
                    Button {
                        language.selection = lang
                    } label: {
                        HStack {
                            Text(lang.nativeName).appText(.bodyLg)
                            Spacer()
                            if language.selection == lang {
                                Image(systemName: "checkmark").foregroundStyle(AppColor.primaryContainer).accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(language.selection == lang ? .isSelected : [])
                }
            } footer: {
                Text("Changes apply immediately. Messages you and your partner write are never translated.")
            }
        }
        .navigationTitle("Language")
        .scrollContentBackground(.hidden)
        .background(AmbientBackground())
    }
}

/// Localized string for non-`Text` contexts (error messages, enum labels, data catalogs, accessibility strings).
/// Follows the in-app language at call time. The English text is the key; use printf specifiers for values:
/// `L("Hello %@", name)`, `L("%lld days left", n)`. Keys are collected from source by `tools/sync_catalog.py`.
func L(_ key: String, _ args: CVarArg...) -> String {
    let format = Bundle.main.localizedString(forKey: key, value: key, table: nil)
    return args.isEmpty ? format : String(format: format, locale: Locale.current, arguments: args)
}
