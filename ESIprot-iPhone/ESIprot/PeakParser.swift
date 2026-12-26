// Reads m/z values that people type or paste.
import Foundation

enum PeakParser {
    enum Reading: Equatable {
        case empty, invalid
        case value(Double)
        /// A value like "1,091" could be either of these.
        case unclear(thousands: String, decimal: String)

        var number: Double? { if case .value(let v) = self { v } else { nil } }
    }

    struct List: Equatable {
        /// As typed, lowest first. Unclear values come last.
        var values: [String]
        var ignored: Int
        var columns: Int
    }

    /// More values than this is a whole spectrum, not a list of charge states.
    static let maxPeaks = 100

    static func read(_ text: String) -> Reading {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return .empty }
        if t.wholeMatch(of: #/[0-9]{1,3},[0-9]{3}/#) != nil {
            return .unclear(thousands: t.replacingOccurrences(of: ",", with: ""), decimal: t.replacingOccurrences(of: ",", with: "."))
        }
        if t.wholeMatch(of: #/[0-9]{1,3}(,[0-9]{3})+(\.[0-9]*)?/#) != nil {
            t = t.replacingOccurrences(of: ",", with: "")
        } else if t.wholeMatch(of: #/[0-9]{1,3}(\.[0-9]{3})+,[0-9]*/#) != nil {
            t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if t.filter({ $0 == "," }).count == 1 {
            t = t.replacingOccurrences(of: ",", with: ".")
        }
        guard t.wholeMatch(of: #/([0-9]+\.?[0-9]*|\.[0-9]+)([eE]\+?[0-9]+)?/#) != nil,
              let value = Double(t), value.isFinite else { return .invalid }
        return value == 0 ? .empty : .value(value)
    }

    static func list(_ text: String) -> List {
        var ignored = 0
        var rows: [[String]] = []
        for line in text.components(separatedBy: .newlines) {
            let cells = line.replacing(#/,(?=\s|$)/#, with: " ")
                .split(whereSeparator: { $0.isWhitespace || $0 == ";" || $0 == "|" })
                .flatMap { splitCommas(String($0)) }
            let numbers = cells.filter {
                switch read($0) {
                case .value, .unclear: return true
                case .invalid: ignored += 1; return false
                case .empty: return false
                }
            }
            if !numbers.isEmpty { rows.append(numbers) }
        }
        var values = rows.flatMap { $0 }
        var columns = 1
        // Several columns usually means m/z and intensity. A list that only rises or falls is all m/z.
        if rows.count > 1, rows.allSatisfy({ $0.count > 1 }), !runsOneWay(values) {
            columns = rows.map(\.count).max() ?? 1
            values = rows.map { $0[0] }
        }
        return List(values: sorted(values), ignored: ignored, columns: columns)
    }

    static func sorted(_ values: [String]) -> [String] {
        values.enumerated()
            .map { (key: read($1).number ?? .infinity, offset: $0, text: $1) }
            .sorted { ($0.key, $0.offset) < ($1.key, $1.offset) }
            .map(\.text)
    }

    static func runsOneWay(_ values: [String]) -> Bool {
        let numbers = values.compactMap { read($0).number }
        guard numbers.count == values.count else { return false }
        let pairs = zip(numbers, numbers.dropFirst())
        return pairs.allSatisfy { $0 < $1 } || pairs.allSatisfy { $0 > $1 }
    }

    /// "1091.7,1182.5" is two peaks, but "1091,7" and "1,091.7" are one.
    private static func splitCommas(_ cell: String) -> [String] {
        guard cell.contains(","), read(cell) == .invalid else { return [cell] }
        return cell.split(separator: ",").map(String.init)
    }
}
