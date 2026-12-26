// Additions to ESIprot: these judge a result and suggest what to check. They never change the
// calculation in Deconvolution.swift. All limits come from massspecjudgment.json.
import Foundation

struct JudgmentSettings: Decodable {
    struct FitLabel: Decodable {
        var goodMaxPpm, checkMaxPpm, goodMinPeaks, goodMinNextBestRatio: Double
    }
    struct Suggestion: Decodable {
        var minPeaks, maxPpm, minImprovementRatio: Double
    }
    var fitLabel: FitLabel
    var missingPeak: Suggestion
    var worstPeak: Suggestion

    enum Problem: Error { case notPositive, limitsOutOfOrder }

    init(json: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: json)
        let values = [fitLabel.goodMaxPpm, fitLabel.checkMaxPpm, fitLabel.goodMinPeaks, fitLabel.goodMinNextBestRatio]
            + [missingPeak, worstPeak].flatMap { [$0.minPeaks, $0.maxPpm, $0.minImprovementRatio] }
        guard values.allSatisfy({ $0.isFinite && $0 > 0 }) else { throw Problem.notPositive }
        guard fitLabel.goodMaxPpm < fitLabel.checkMaxPpm else { throw Problem.limitsOutOfOrder }
    }

    /// Nil if the file is missing or unusable. The app then shows results without a fit label.
    static let bundled: JudgmentSettings? = Bundle.main.url(forResource: "massspecjudgment", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? JudgmentSettings(json: $0) }
}

struct FitLabel: Equatable {
    enum Level { case good, check, poor }
    let level: Level
    let ppm: Double
    let reason: String
}

/// `index` counts from 0 in the ascending list of peaks.
enum Advice: Equatable {
    case missingPeak(after: Int, expected: Double, mass: Double)
    case worstPeak(index: Int, expected: Double, mass: Double)
}

enum FitJudge {
    struct Fit {
        let mass: Double
        let deviation: Double
        let firstCharge: Int
        var ppm: Double { deviation / mass * 1_000_000 }
    }

    /// Tries every charge for peak 1. `offsets` says how many charges each peak is below peak 1.
    static func best(_ mz: [Double], offsets: [Int], charges: ClosedRange<Int>, skipping: Int? = nil) -> Fit? {
        var best: Fit?
        let lowest = max(charges.lowerBound, (offsets.last ?? 0) + 1)
        guard mz.count >= 2, lowest <= charges.upperBound else { return nil }
        for first in lowest...charges.upperBound where first != skipping {
            let masses = zip(mz, offsets).map { ($0 - ESIprot.proton) * Double(first - $1) }
            let mean = masses.reduce(0, +) / Double(masses.count)
            let squares = masses.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
            let deviation = (squares / Double(masses.count - 1)).squareRoot()
            if deviation < (best?.deviation ?? .infinity) { best = Fit(mass: mean, deviation: deviation, firstCharge: first) }
        }
        return best
    }

    static func label(_ mz: [Double], result: Deconvolution, maxCharge: Int, settings: JudgmentSettings) -> FitLabel {
        let limits = settings.fitLabel
        let ppm = result.deviation / result.mass * 1_000_000
        let first = result.peaks[0].charge
        let about = "\(ppm.formatted(.number.precision(.fractionLength(0)))) ppm"
        // Look beyond the chosen charge range: narrowing it doesn't make the evidence stronger.
        let next = best(mz, offsets: Array(mz.indices), charges: 1...(max(100, maxCharge) + 1), skipping: first)

        if ppm > limits.checkMaxPpm {
            return FitLabel(level: .poor, ppm: ppm, reason: "The peaks disagree by \(about), so this mass is probably wrong.")
        }
        if ppm > limits.goodMaxPpm {
            return FitLabel(level: .check, ppm: ppm, reason: "The peaks agree only to \(about). Check the values.")
        }
        if Double(mz.count) < limits.goodMinPeaks {
            return FitLabel(level: .check, ppm: ppm, reason: "Enter at least \(Int(limits.goodMinPeaks.rounded(.up))) peaks to confirm the charge.")
        }
        if let next, next.deviation < limits.goodMinNextBestRatio * result.deviation {
            return FitLabel(level: .check, ppm: ppm, reason: next.deviation < result.deviation
                ? "\(next.firstCharge)+ fits peak 1 better, but is outside your charge range."
                : "\(next.firstCharge)+ fits peak 1 almost as well as \(first)+. Add more peaks to be sure.")
        }
        return FitLabel(level: .good, ppm: ppm, reason: "The peaks agree to \(about), and no other charge fits nearly as well.")
    }

    /// Looks for one missing peak, then for one peak that doesn't belong. Nil if neither is convincing.
    static func advice(_ mz: [Double], charges: ClosedRange<Int>, settings: JudgmentSettings) -> Advice? {
        // Peaks that already agree need no advice, even if the charge is uncertain.
        guard let plain = best(mz, offsets: Array(mz.indices), charges: charges),
              plain.ppm > settings.fitLabel.goodMaxPpm else { return nil }
        func convincing(_ fit: Fit, _ rule: JudgmentSettings.Suggestion) -> Bool {
            fit.ppm <= rule.maxPpm && fit.deviation * rule.minImprovementRatio <= plain.deviation
        }

        if Double(mz.count) >= settings.missingPeak.minPeaks {
            let gaps = (1..<mz.count).compactMap { gap in
                best(mz, offsets: mz.indices.map { $0 < gap ? $0 : $0 + 1 }, charges: charges).map { (gap: gap, fit: $0) }
            }
            if let found = gaps.min(by: { $0.fit.deviation < $1.fit.deviation }), convincing(found.fit, settings.missingPeak) {
                let charge = found.fit.firstCharge - found.gap
                return .missingPeak(after: found.gap - 1, expected: found.fit.mass / Double(charge) + ESIprot.proton, mass: found.fit.mass)
            }
        }
        if Double(mz.count) >= settings.worstPeak.minPeaks {
            let without = mz.indices.compactMap { k -> (index: Int, charge: Int, fit: Fit)? in
                let others = mz.indices.filter { $0 != k }
                // Offsets count from the lowest remaining peak and keep the gap that peak k leaves.
                let offsets = others.map { $0 - others[0] }
                return best(others.map { mz[$0] }, offsets: offsets, charges: charges)
                    .map { (index: k, charge: $0.firstCharge + others[0] - k, fit: $0) }
            }
            if let found = without.min(by: { $0.fit.deviation < $1.fit.deviation }), found.charge > 0,
               convincing(found.fit, settings.worstPeak) {
                return .worstPeak(index: found.index, expected: found.fit.mass / Double(found.charge) + ESIprot.proton, mass: found.fit.mass)
            }
        }
        return nil
    }
}
