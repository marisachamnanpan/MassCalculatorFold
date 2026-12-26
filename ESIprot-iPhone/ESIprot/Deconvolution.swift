// Swift port of the calculation in ESIprot 1.1 by Robert Winkler (GPLv3).
// https://codeberg.org/LabABI/ESIprot
import Foundation

struct PeakResult: Identifiable {
    let id: Int
    let mz: Double
    let charge: Int
    let mass: Double
    let error: Double
}

struct Deconvolution {
    let mass: Double
    let deviation: Double
    let peaks: [PeakResult]
}

enum InputError: Error, Equatable {
    case invalidNumber(Int), tooFewPeaks, gap, notAscending, chargeRange, noMatch

    var message: String {
        switch self {
        case .invalidNumber(let n): return "Peak \(n) isn't a valid m/z value."
        case .tooFewPeaks: return "Enter at least two peaks."
        case .gap: return "Fill the peaks in order, without leaving an empty box between them."
        case .notAscending: return "Enter the peaks from lowest to highest m/z."
        case .chargeRange: return "Charges must be whole numbers from 1 to 1000, with the minimum no higher than the maximum."
        case .noMatch: return "No matching charge states found. Check the peaks and the charge range."
        }
    }
}

enum ESIprot {
    // Hydrogen atomic weight minus the electron mass, as in ESIprot 1.1.
    static let proton = 1.00794 - 0.0005485799

    static func parse(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    static func peaks(from fields: [String]) throws -> [Double] {
        var values: [Double] = []
        var sawEmpty = false
        for (i, field) in fields.enumerated() {
            let text = field.trimmingCharacters(in: .whitespaces)
            if text.isEmpty { sawEmpty = true; continue }
            guard let value = parse(text), value.isFinite, value >= 0 else { throw InputError.invalidNumber(i + 1) }
            if value == 0 { sawEmpty = true; continue }
            if sawEmpty { throw InputError.gap }
            values.append(value)
        }
        return values
    }

    /// `minCharge...maxCharge` is the charge tried for the first (lowest m/z) peak;
    /// each following peak carries one charge less.
    static func calculate(_ mz: [Double], minCharge: Int = 1, maxCharge: Int = 100) throws -> Deconvolution {
        guard mz.count >= 2 else { throw InputError.tooFewPeaks }
        guard zip(mz, mz.dropFirst()).allSatisfy({ $0 < $1 }) else { throw InputError.notAscending }
        guard minCharge >= 1, maxCharge <= 1000, minCharge <= maxCharge else { throw InputError.chargeRange }

        var best: Deconvolution?
        for first in minCharge...maxCharge where first - mz.count + 1 >= 1 {
            let masses = mz.enumerated().map { ($1 - proton) * Double(first - $0) }
            let mean = masses.reduce(0, +) / Double(masses.count)
            let squares = masses.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
            let deviation = (squares / Double(masses.count - 1)).squareRoot()
            // ESIprot only accepts solutions below 1000 Da.
            if deviation < (best?.deviation ?? 1000) {
                best = Deconvolution(mass: mean, deviation: deviation, peaks: mz.indices.map {
                    PeakResult(id: $0, mz: mz[$0], charge: first - $0, mass: masses[$0], error: masses[$0] - mean)
                })
            }
        }
        guard let best else { throw InputError.noMatch }
        return best
    }
}
