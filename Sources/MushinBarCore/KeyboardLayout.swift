import Foundation

public enum KeyboardLayout {
    private static let cyrillicToLatin: [Character: Character] = {
        let cyrillic = Array("йцукенгшщзхъфывапролджэячсмитьбюё")
        let latin = Array("qwertyuiop[]asdfghjkl;'zxcvbnm,.`")
        return Dictionary(uniqueKeysWithValues: zip(cyrillic, latin))
    }()

    public static func latin(_ text: String) -> String {
        String(text.map { ch in
            if let mapped = cyrillicToLatin[ch] { return mapped }
            let lower = Character(ch.lowercased())
            if let mapped = cyrillicToLatin[lower] { return Character(mapped.uppercased()) }
            return ch
        })
    }

    public static func swap(_ text: String, pairs: [(Character, Character)]) -> String {
        let first = Set(pairs.map(\.0))
        let second = Set(pairs.map(\.1))
        let firstOnly = text.filter { first.contains($0) && !second.contains($0) }.count
        let secondOnly = text.filter { second.contains($0) && !first.contains($0) }.count
        let directed = secondOnly > firstOnly ? pairs.map { ($0.1, $0.0) } : pairs
        let mapping = Dictionary(directed) { kept, _ in kept }
        return String(text.map { mapping[$0] ?? $0 })
    }
}
