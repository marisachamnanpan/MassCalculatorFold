// Turns what is typed into a result, a fit label and messages for the screen.
import Foundation

struct Evaluation {
    enum Issue: Equatable {
        case notANumber, tooSmall, sameAs(Int)
        case unclear(thousands: String, decimal: String)

        var message: String {
            switch self {
            case .notANumber: "This isn't a valid m/z value."
            case .tooSmall: "This is too small to be an m/z value."
            case .sameAs(let row): "This is the same as peak \(row + 1)."
            case .unclear: "Which number is this?"
            }
        }
    }

    /// Problems by row.
    private(set) var issues: [Int: Issue] = [:]
    /// The rows with a value, lowest m/z first. `result.peaks` is in the same order.
    private(set) var order: [Int] = []
    private(set) var result: Deconvolution?
    private(set) var label: FitLabel?
    private(set) var advice: Advice?
    private(set) var problem: String?
    private(set) var chargeProblem: String?

    init() {}

    init(rows: [String], minCharge: String, maxCharge: String, settings: JudgmentSettings?) {
        var values: [(row: Int, mz: Double)] = []
        for (row, text) in rows.enumerated() {
            switch PeakParser.read(text) {
            case .empty: break
            case .invalid: issues[row] = .notANumber
            case .unclear(let thousands, let decimal): issues[row] = .unclear(thousands: thousands, decimal: decimal)
            case .value(let mz):
                if mz <= ESIprot.proton { issues[row] = .tooSmall }
                else if let twin = values.first(where: { $0.mz == mz }) { issues[row] = .sameAs(twin.row) }
                else { values.append((row, mz)) }
            }
        }
        values.sort { $0.mz < $1.mz }
        order = values.map(\.row)

        guard let low = Int(minCharge.trimmingCharacters(in: .whitespaces)),
              let high = Int(maxCharge.trimmingCharacters(in: .whitespaces)),
              low >= 1, high <= 1000, low <= high else {
            chargeProblem = InputError.chargeRange.message
            return
        }
        guard issues.isEmpty, values.count >= 2 else { return }

        let mz = values.map(\.mz)
        do {
            let result = try ESIprot.calculate(mz, minCharge: low, maxCharge: high)
            self.result = result
            if let settings { label = FitJudge.label(mz, result: result, maxCharge: high, settings: settings) }
        } catch {
            problem = (error as? InputError)?.message ?? error.localizedDescription
        }
        if let settings, label?.level != .good { advice = FitJudge.advice(mz, charges: low...high, settings: settings) }
    }

    /// The row number people see for a peak in `result.peaks`.
    func rowNumber(_ peak: Int) -> Int { order[peak] + 1 }

    /// The row that most likely holds a typo.
    var suspectRow: Int? {
        if case .worstPeak(let index, _, _) = advice { order[index] } else { nil }
    }
}
