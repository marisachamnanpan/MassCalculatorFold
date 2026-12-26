import SwiftUI

struct ContentView: View {
    private struct PeakRow: Identifiable, Equatable {
        let id = UUID()
        var text = ""
    }
    private enum Field: Hashable { case peak(UUID), minCharge, maxCharge }
    /// What just happened to the whole list, and the rows to go back to.
    private struct Notice { let text: String; let undo: [PeakRow]? }
    /// Everything a result depends on.
    private struct Inputs: Equatable { let rows: [PeakRow]; let minCharge: String; let maxCharge: String }

    private static let example = ["1091.7", "1182.5", "1290.0", "1418.8", "1576.3", "1773.3"]
    private static let blankRows = 4

    @State private var rows = Self.makeRows([])
    @State private var minCharge = "1"
    @State private var maxCharge = "100"
    @State private var showsCharges = false
    @State private var evaluation = Evaluation()
    @State private var notice: Notice?
    @FocusState private var focus: Field?
    @Environment(\.horizontalSizeClass) private var widthClass

    // iPhone Duo, folded or open: the buttons go in the strip under the clock.
    @Environment(\.hasSideStrip) private var hasSideStrip

    // Regular width covers iPhone Duo's inner display, iPad and large iPhones in landscape.
    private var isWide: Bool { widthClass == .regular }
    private var inputs: Inputs { Inputs(rows: rows, minCharge: minCharge, maxCharge: maxCharge) }
    private var hasOutput: Bool { evaluation.result != nil || evaluation.problem != nil }

    private static func makeRows(_ texts: [String]) -> [PeakRow] {
        texts.map { PeakRow(text: $0) } + (texts.count..<max(blankRows, texts.count)).map { _ in PeakRow() }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                // One container whose layout changes, so typed values, focus and scroll
                // position survive opening, closing and turning the phone.
                let panes = PaneLayout(proxy: proxy, isWide: isWide)
                panes.layout {
                    inputForm(bottomInset: proxy.safeAreaInsets.bottom)
                        .frame(width: panes.firstWidth, height: panes.firstHeight)
                    if isWide {
                        resultPane
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .background(Self.paneBackground)
            .navigationTitle("ESIprot")
            .task(id: inputs) {
                // Wait for a pause in typing, so half-typed numbers don't flash a poor fit.
                if focus != nil { try? await Task.sleep(for: .milliseconds(600)) }
                if !Task.isCancelled { evaluate() }
            }
            .onChange(of: focus) { old, new in
                if case .peak = old, new == nil { sortRows() }
            }
        }
    }

    private static var paneBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color.clear
        #endif
    }

    // MARK: Input

    private func inputForm(bottomInset: CGFloat) -> some View {
        ScrollViewReader { scroller in
            Form {
                Section {
                    ForEach($rows) { $row in
                        peakRow($row, index: rows.firstIndex { $0.id == row.id } ?? 0)
                    }
                    .onDelete { rows.remove(atOffsets: $0) }
                    HStack {
                        Button("Add peak", systemImage: "plus") { addRow() }
                            .buttonStyle(.borderless)
                            .disabled(rows.count >= PeakParser.maxPeaks)
                        Spacer()
                        // The system's own button: it reads the clipboard without asking for permission.
                        // It can't go in iPhone Duo's side strip, so it is here in every layout.
                        PasteButton(payloadType: String.self) { paste($0) }
                            .buttonBorderShape(.capsule)
                            .controlSize(.small)
                    }
                    if let notice { noticeRow(notice) }
                } header: { Text("Peaks (m/z)") } footer: {
                    Text("Enter neighbouring charge states, with none skipped. They are sorted for you.")
                }
                Section {
                    DisclosureGroup(isExpanded: $showsCharges) {
                        chargeRow("Minimum", text: $minCharge, field: .minCharge)
                        chargeRow("Maximum", text: $maxCharge, field: .maxCharge)
                    } label: {
                        LabeledContent("Charge range of peak 1", value: "\(minCharge)–\(maxCharge)")
                    }
                    if let problem = evaluation.chargeProblem { problemText(problem) }
                }
                if !isWide { output }
                Section {
                    Link("Winkler R. (2010), Rapid Commun. Mass Spectrom. 24:285–294",
                         destination: URL(string: "https://doi.org/10.1002/rcm.4384")!)
                    Link("Original ESIprot source code", destination: URL(string: "https://codeberg.org/LabABI/ESIprot")!)
                    NavigationLink("License (GPLv3)") { LicenseView() }
                } header: { Text("About") } footer: {
                    Text("Unofficial iPhone version of ESIprot 1.1 by Robert Winkler. Fit labels and suggestions are additions. All calculations happen on this device.")
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isWide && hasOutput { summaryBar(scroller) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Hidden while typing, to leave room for the peaks. Done brings it back.
                if focus == nil && !hasSideStrip { actionBar(bottomInset: bottomInset) }
            }
            .toolbar {
                #if os(iOS)
                if focus == nil && hasSideStrip {
                    // The system moves bottom bar items into the side strip.
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button("Use example peaks", systemImage: "testtube.2") { replace(with: Self.example, "Example peaks added.") }
                        Button("Clear", systemImage: "trash", role: .destructive) { replace(with: [], "Peaks cleared.") }
                            .tint(.red)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Button("Next") { focusNext() }
                    Spacer()
                    Button("Done") { focus = nil }
                }
                #endif
            }
        }
    }

    private func peakRow(_ row: Binding<PeakRow>, index: Int) -> some View {
        let peak = evaluation.order.firstIndex(of: index).flatMap { i in evaluation.result.map { $0.peaks[i] } }
        let isSuspect = evaluation.suspectRow == index
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Peak \(index + 1)")
                TextField("m/z", text: row.text)
                    .multilineTextAlignment(.trailing)
                    .focused($focus, equals: .peak(row.wrappedValue.id))
                    .accessibilityLabel("Peak \(index + 1), m/z")
                    .onChange(of: row.wrappedValue.text) { _, text in spreadList(text, from: row.wrappedValue.id) }
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                if let peak {
                    Text("\(peak.charge)+").foregroundStyle(.secondary).monospacedDigit()
                        .accessibilityLabel("charge \(peak.charge)")
                }
                if isSuspect {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .accessibilityLabel("Check this peak")
                }
            }
            if let issue = evaluation.issues[index] {
                problemText(issue.message)
                if case .unclear(let thousands, let decimal) = issue {
                    HStack {
                        Button(thousands) { resolveCommas(asThousands: true) }
                        Button(decimal) { resolveCommas(asThousands: false) }
                    }
                    .buttonStyle(.bordered)
                }
            } else if isSuspect, case .worstPeak(_, let expected, _) = evaluation.advice {
                Text("Expected about \(format(expected))").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .listRowBackground(isSuspect ? Color.orange.opacity(0.15) : nil)
    }

    private func chargeRow(_ title: String, text: Binding<String>, field: Field) -> some View {
        HStack {
            Text(title)
            TextField(title, text: text)
                .multilineTextAlignment(.trailing)
                .focused($focus, equals: field)
                .accessibilityLabel("\(title) charge of peak 1")
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
        }
    }

    private func problemText(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.red)
    }

    private func noticeRow(_ notice: Notice) -> some View {
        HStack {
            Text(notice.text).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            if let undo = notice.undo {
                Button("Undo") { focus = nil; rows = undo; self.notice = nil }.buttonStyle(.borderless)
            }
        }
    }

    /// Stays on screen while the form scrolls.
    private func actionBar(bottomInset: CGFloat) -> some View {
        // Use part of the empty strip around the home indicator, but stay clear of the
        // indicator itself.
        let reclaimed = min(max(bottomInset - 14, 0), 20)
        return HStack(spacing: 8) {
            Button { replace(with: Self.example, "Example peaks added.") } label: {
                Text("Example").frame(maxWidth: .infinity).padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Use example peaks")
            Button(role: .destructive) { replace(with: [], "Peaks cleared.") } label: {
                Text("Clear").frame(maxWidth: .infinity).padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .tint(.red)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal)
        .padding(.top, 6)
        .padding(.bottom, reclaimed > 0 ? -reclaimed : 6)
        .background(.bar)
    }

    // MARK: Output

    /// Keeps the mass and fit label in view while peaks are edited.
    private func summaryBar(_ scroller: ScrollViewProxy) -> some View {
        Button {
            focus = nil
            withAnimation { scroller.scrollTo("output", anchor: .top) }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack { summaryMass; Spacer(); fitBadge }
                VStack(alignment: .leading, spacing: 4) { summaryMass; fitBadge }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Not into the top safe area, where it would cover the title.
        .background(.bar, ignoresSafeAreaEdges: .horizontal)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityHint("Shows the details")
    }

    @ViewBuilder private var summaryMass: some View {
        if let result = evaluation.result {
            Text("\(format(result.mass)) Da").font(.title3.bold()).monospacedDigit()
        } else {
            Text("No mass found").font(.title3.bold())
        }
    }

    @ViewBuilder private var fitBadge: some View {
        if let label = evaluation.label {
            Label {
                Text(label.level.title).fontWeight(.semibold)
            } icon: {
                Image(systemName: label.level.symbol).foregroundStyle(label.level.color)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(label.level.color.opacity(0.18), in: Capsule())
        } else if evaluation.result != nil {
            Text("Fit limits unavailable").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var resultPane: some View {
        if hasOutput {
            Form { output }
        } else {
            ContentUnavailableView("No result yet", systemImage: "chart.bar.xaxis",
                                   description: Text(evaluation.issues.isEmpty && evaluation.chargeProblem == nil
                                                     ? "Enter or paste at least two peaks." : "Fix the marked values to see a result."))
        }
    }

    @ViewBuilder private var output: some View {
        if let problem = evaluation.problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }.id("output")
        }
        if let result = evaluation.result {
            Section("Result") {
                LabeledContent("Molecular weight", value: "\(format(result.mass)) Da").bold().id("output")
                LabeledContent("Std. deviation", value: "\(format(result.deviation)) Da")
                if let label = evaluation.label {
                    VStack(alignment: .leading, spacing: 6) {
                        fitBadge
                        Text(label.reason).font(.subheadline).foregroundStyle(.secondary)
                    }
                } else { fitBadge }
            }
            .textSelection(.enabled)
        }
        if let advice = evaluation.advice { adviceSection(advice) }
        if let result = evaluation.result {
            Section("By peak") {
                ForEach(result.peaks) { p in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("m/z \(format(p.mz))"); Spacer(); Text("\(p.charge)+").bold() }
                        HStack { Text("\(format(p.mass)) Da"); Spacer(); Text("error \(format(p.error)) Da") }
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .monospacedDigit()
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func adviceSection(_ advice: Advice) -> some View {
        Section("Suggestion") {
            switch advice {
            case .missingPeak(let after, let expected, let mass):
                Label("A peak may be missing near m/z \(format(expected)), between peaks \(evaluation.rowNumber(after)) and \(evaluation.rowNumber(after + 1)).",
                      systemImage: "questionmark.circle")
                Text("If you see it in your spectrum, add it. The mass would then be about \(format(mass)) Da.")
                    .font(.subheadline).foregroundStyle(.secondary)
            case .worstPeak(let index, let expected, let mass):
                Label("Peak \(evaluation.rowNumber(index)) doesn't match the others. Check it for a typo.", systemImage: "exclamationmark.triangle")
                Text("The other peaks suggest m/z \(format(expected)) here, and a mass of about \(format(mass)) Da.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)))
    }

    // MARK: Actions

    private func evaluate() {
        let old = evaluation
        evaluation = Evaluation(rows: rows.map(\.text), minCharge: minCharge, maxCharge: maxCharge, settings: .bundled)
        if evaluation.chargeProblem != nil { showsCharges = true }
        if let result = evaluation.result, result.mass != old.result?.mass || evaluation.label != old.label {
            AccessibilityNotification.Announcement("\(format(result.mass)) daltons. \(evaluation.label?.level.title ?? "")").post()
        }
    }

    private func sortRows() {
        let readings = rows.map { PeakParser.read($0.text) }
        // Leave the rows alone while any of them still needs fixing.
        guard readings.allSatisfy({ $0.number != nil || $0 == .empty }) else { return }
        let sorted = zip(rows, readings).enumerated()
            .sorted { ($0.element.1.number ?? .infinity, $0.offset) < ($1.element.1.number ?? .infinity, $1.offset) }
            .map(\.element.0)
        guard sorted != rows else { return }
        withAnimation { rows = sorted }
        evaluate()
    }

    private func addRow() {
        let row = PeakRow()
        rows.append(row)
        // The field must be on screen before it can take the keyboard.
        DispatchQueue.main.async { focus = .peak(row.id) }
    }

    private func focusNext() {
        switch focus {
        case .peak(let id):
            guard let i = rows.firstIndex(where: { $0.id == id }) else { return }
            if i + 1 < rows.count { focus = .peak(rows[i + 1].id) }
            else if rows.count < PeakParser.maxPeaks { addRow() }
        case .minCharge: focus = .maxCharge
        case .maxCharge, nil: focus = nil
        }
    }

    private func replace(with texts: [String], _ message: String) {
        let hadPeaks = rows.contains { !$0.text.isEmpty }
        let old = rows
        focus = nil
        rows = Self.makeRows(texts)
        notice = hadPeaks ? Notice(text: message, undo: old) : (texts.isEmpty ? nil : Notice(text: message, undo: nil))
    }

    private func paste(_ texts: [String]) {
        let list = PeakParser.list(texts.joined(separator: "\n"))
        guard !list.values.isEmpty else {
            notice = Notice(text: "No m/z values found in what you copied.", undo: nil)
            return
        }
        guard list.values.count <= PeakParser.maxPeaks else {
            notice = Notice(text: "That looks like a whole spectrum (\(list.values.count.formatted()) values). Copy only the peaks.", undo: nil)
            return
        }
        var message = list.values.count == 1 ? "1 peak pasted." : "\(list.values.count) peaks pasted, lowest first."
        if list.columns > 1 { message += " Only the first of \(list.columns) columns was used." }
        if list.ignored > 0 { message += " Text that isn't a number was left out." }
        replace(with: list.values, message)
    }

    /// A list pasted into one box fills the boxes below too. iOS puts it all on one line, so only
    /// accept numbers that run one way: others could be intensities.
    private func spreadList(_ text: String, from id: UUID) {
        let values = PeakParser.list(text).values
        guard values.count > 1, PeakParser.runsOneWay(values), let i = rows.firstIndex(where: { $0.id == id }),
              rows.count + values.count <= PeakParser.maxPeaks else { return }
        let others = rows.enumerated().filter { $0.offset != i && !$0.element.text.isEmpty }.map(\.element.text)
        focus = nil
        rows = Self.makeRows(PeakParser.sorted(others + values))
        notice = Notice(text: "\(values.count) peaks pasted, lowest first.", undo: nil)
    }

    private func resolveCommas(asThousands: Bool) {
        focus = nil
        for i in rows.indices {
            if case .unclear(let thousands, let decimal) = PeakParser.read(rows[i].text) { rows[i].text = asThousands ? thousands : decimal }
        }
        sortRows()
    }
}

private extension FitLabel.Level {
    var title: String {
        switch self {
        case .good: "Good fit"
        case .check: "Check"
        case .poor: "Poor fit"
        }
    }
    var symbol: String {
        switch self {
        case .good: "checkmark.circle.fill"
        case .check: "exclamationmark.triangle.fill"
        case .poor: "xmark.octagon.fill"
        }
    }
    var color: Color {
        switch self {
        case .good: .green
        case .check: .orange
        case .poor: .red
        }
    }
}

private extension EnvironmentValues {
    /// Whether the system keeps a strip at the side of the screen for the clock and toolbar buttons.
    var hasSideStrip: Bool {
        if #available(iOS 27.1, macOS 27.1, *) { toolbarVerticalEdge != nil } else { false }
    }
}

/// Places the two panes on either side of iPhone Duo's fold, or in equal columns without one.
private struct PaneLayout {
    var layout = AnyLayout(HStackLayout(spacing: 0))
    var firstWidth: CGFloat?
    var firstHeight: CGFloat?

    init(proxy: GeometryProxy, isWide: Bool) {
        guard isWide else { return }
        firstWidth = proxy.size.width / 2
        guard #available(iOS 27.1, macOS 27.1, *),
              // Include the fold while flat, so nothing jumps when the phone starts to fold.
              let fold = proxy.reservedRegions(kind: .division, options: .includeInactive).first?.frame
        else { return }
        if fold.height > fold.width {
            layout = AnyLayout(HStackLayout(spacing: fold.width))
            firstWidth = max(fold.minX, 0)
        } else {
            layout = AnyLayout(VStackLayout(spacing: fold.height))
            firstWidth = nil
            firstHeight = max(fold.minY, 0)
        }
    }
}

struct LicenseView: View {
    private let text = Bundle.main.url(forResource: "GPLv3", withExtension: "txt")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "See https://www.gnu.org/licenses/gpl-3.0.html"
    var body: some View {
        ScrollView { Text(text).font(.footnote).padding() }.navigationTitle("License")
    }
}
