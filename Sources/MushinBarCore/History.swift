public enum History {
    public static func recording<T: Equatable>(_ item: T, in items: [T], limit: Int) -> [T] {
        Array(([item] + items.filter { $0 != item }).prefix(limit))
    }
}
