import Foundation

/// Bölümlerin atış sayıları ve üretim tuzu (YarnPopperBalanceTests ile ölçülür).
public enum YarnPopperTuning {
    public struct Entry: Sendable, Equatable {
        public let salt: Int
        public let shots: Int
    }

    public static func entry(_ number: Int) -> Entry {
        let index = number - 1
        guard table.indices.contains(index) else { return Entry(salt: 0, shots: 30) }
        return Entry(salt: table[index].0, shots: table[index].1)
    }

    static let table: [(Int, Int)] = []
}
