import Foundation

enum HiddenApps {
    private static let key = "hiddenApps"

    static var paths: [String] {
        get { UserDefaults.standard.stringArray(forKey: key) ?? [] }
        set { UserDefaults.standard.set(Array(Set(newValue)), forKey: key) }
    }
}
