// Run from the project folder: sh tests/run.sh
import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) { if !ok { failures += 1; print("FAIL  \(what)") } }
func near(_ a: Double?, _ b: Double, _ what: String, within d: Double = 0.01) {
    check(a.map { abs($0 - b) <= d } ?? false, "\(what): got \(a.map { "\($0)" } ?? "nothing"), expected \(b)")
}

let json = try Data(contentsOf: URL(fileURLWithPath: "ESIprot-iPhone/ESIprot/massspecjudgment.json"))
let settings = try JudgmentSettings(json: json)
let example = ["1091.7", "1182.5", "1290.0", "1418.8", "1576.3", "1773.3"]
func swapped(_ v: String) -> [String] { example.map { $0 == "1290.0" ? v : $0 } }
let leftOut = example.filter { $0 != "1290.0" }
func evaluate(_ rows: [String], _ low: String = "1", _ high: String = "100", _ s: JudgmentSettings? = settings) -> Evaluation {
    Evaluation(rows: rows, minCharge: low, maxCharge: high, settings: s)
}

// The original calculation still gives the README values.
let good = evaluate(example)
near(good.result?.mass, 14178.29, "example mass"); near(good.result?.deviation, 0.57, "example SD")
check(good.result?.peaks.map(\.charge) == [13, 12, 11, 10, 9, 8], "example charges")

// Fit labels match the README.
for (rows, level, ppm, mass) in [(example, FitLabel.Level.good, 40.0, 14178.29), (swapped("1290.5"), .check, 183, 14179.21),
                                 (swapped("1299"), .poor, 2869, 14194.79), (leftOut, .poor, 27248, 10908.70)] {
    let e = evaluate(rows)
    check(e.label?.level == level, "level for \(rows)"); near(e.label?.ppm, ppm, "ppm for \(rows)", within: 0.6)
    near(e.result?.mass, mass, "mass for \(rows)", within: 0.02)
}
check(good.advice == nil, "no advice for good peaks")
check(evaluate(Array(example.prefix(2))).label?.level == .check, "two peaks are never good")
check(evaluate(Array(example.prefix(2))).advice == nil, "no advice for two peaks")

// Typos and missing peaks.
if case .worstPeak(let i, let expected, let mass) = evaluate(swapped("1299")).advice {
    check(i == 2, "typo is peak 3"); near(expected, 1289.93, "typo expected"); near(mass, 14178.16, "typo mass")
} else { check(false, "typo advice") }
for k in 1...4 {
    var rows = example; let gone = Double(rows.remove(at: k))!
    if case .missingPeak(let after, let expected, let mass) = evaluate(rows).advice {
        check(after == k - 1, "gap position \(k)"); near(expected, gone, "missing m/z \(k)", within: 0.3); near(mass, 14178.3, "missing mass \(k)", within: 0.5)
    } else { check(false, "missing peak \(k)") }
}
for k in example.indices {
    var rows = example; rows[k] = String(Double(rows[k])! + 6)
    check(evaluate(rows).suspectRow == k, "typo in peak \(k + 1) is found")
}
// Row numbers survive any typing order.
let shuffled = ["1773.3", "", "1299", "1091.7", "1576.3", "1182.5", "1418.8"]
check(evaluate(shuffled).suspectRow == 2, "suspect row when unsorted")
near(evaluate(shuffled).result?.mass, 14194.79, "unsorted mass")

// A better charge outside the chosen range, and advice even when no mass is found.
check(evaluate(example, "14", "14").label?.level == .poor, "wrong forced charge")
let heavy = [70, 69, 67, 66, 65].map { String(format: "%.1f", 300_000.0 / Double($0) + ESIprot.proton) }
let none = evaluate(heavy, "20", "80")
if case .missingPeak = none.advice {} else { check(false, "advice for a heavy protein with a gap") }

// Settings.
check(evaluate(example, "1", "100", nil).label == nil && evaluate(example, "1", "100", nil).result != nil, "no label without settings")
let text = String(decoding: json, as: UTF8.self)
for (a, b) in [("\"goodMaxPpm\": 100", "\"goodMaxPpm\": 500"), ("\"goodMaxPpm\": 100", "\"goodMaxPpm\": \"100\""), ("\"minPeaks\": 4", "\"minPeaks\": -1"), ("\"goodMinPeaks\": 3,", "")] {
    check(text.contains(a) && (try? JudgmentSettings(json: Data(text.replacingOccurrences(of: a, with: b).utf8))) == nil, "refuses \(b)")
}
let strict = try JudgmentSettings(json: Data(text.replacingOccurrences(of: "\"goodMaxPpm\": 100", with: "\"goodMaxPpm\": 10").utf8))
check(evaluate(example, "1", "100", strict).label?.level == .check, "labels follow the settings")

// Reading numbers.
for (t, v) in [("1091,7", 1091.7), ("1,091.7", 1091.7), ("1.091,7", 1091.7), ("1.0917E+03", 1091.7), (" 1091.7 ", 1091.7), ("12,345,678", 12345678), (".5", 0.5)] {
    near(PeakParser.read(t).number, v, "reads \(t)", within: 1e-9)
}
check(PeakParser.read("1,091") == .unclear(thousands: "1091", decimal: "1.091"), "1,091 is unclear")
for t in ["abc", "-5", "1.2.3", "1091.7x", "1091.7 1182.5", "١٢٣"] { check(PeakParser.read(t) == .invalid, "refuses \(t)") }
for t in ["", " ", "0", "0.0"] { check(PeakParser.read(t) == .empty, "empty \(t)") }

// Pasted lists.
let three = ["1091.7", "1182.5", "1290.0"]
for t in ["1290.0\n1091.7\n1182.5", "1290.0\r\n1182.5\r\n1091.7\r\n", "1091.7, 1182.5, 1290.0", "1091.7,1182.5,1290.0", "1091.7 1182.5 1290.0",
          "1091.7;1182.5;1290.0", "1091.7\t1182.5\n1290.0", "m/z\n1091.7\n1182.5\n1290.0", "1091.7,\n1182.5,\n1290.0"] {
    check(PeakParser.list(t).values == three, "list \(t.debugDescription) gave \(PeakParser.list(t).values)")
}
check(PeakParser.list("1290,0\n1091,7").values == ["1091,7", "1290,0"], "decimal comma list")
check(PeakParser.list("1,290.0\n1,091.7").values == ["1,091.7", "1,290.0"], "thousands list")
check(PeakParser.list("m/z\n1091.7").ignored == 1, "counts ignored text")
let table = PeakParser.list("m/z\tIntensity\n1182.5\t900\n1091.7\t5000\n1290.0\t300")
check(table.values == three && table.columns == 2, "intensity column is left out")
check(PeakParser.list("1091.7 1182.5\n1290.0 1418.8").values.count == 4, "wrapped rows are kept")

// Problems beside the right row.
let bad = evaluate(["1091.7", "abc", "1091.7", "1,182", "0.5"])
check(bad.issues == [1: .notANumber, 2: .sameAs(0), 3: .unclear(thousands: "1182", decimal: "1.182"), 4: .tooSmall], "issues by row")
check(bad.result == nil, "no result with issues")
for (a, b) in [("5", "2"), ("", "9"), ("0", "9"), ("1", "1001")] { check(evaluate(example, a, b).chargeProblem != nil, "charge range \(a)-\(b)") }

print(failures == 0 ? "Phase 1: all checks passed" : "Phase 1: \(failures) failed")
exit(failures == 0 ? 0 : 1)
