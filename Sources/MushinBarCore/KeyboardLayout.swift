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
}
