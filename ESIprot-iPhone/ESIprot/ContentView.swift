import SwiftUI

struct ContentView: View {
    private static let example = ["1091.7", "1182.5", "1290.0", "1418.8", "1576.3", "1773.3", "", "", ""]

    @State private var fields = Array(repeating: "", count: 9)
    @State private var minCharge = "1"
    @State private var maxCharge = "100"
    @State private var result: Deconvolution?
    @State private var problem: String?
    @FocusState private var focus: Int?
    @Environment(\.horizontalSizeClass) private var widthClass

    @Environment(\.hasSideStrip) private var hasSideStrip

    // Folded iPhone Duo: the buttons go in the strip under the camera and clock.
    private var usesSideStrip: Bool { hasSideStrip && !isWide }

    // Regular width covers iPhone Duo's inner display, iPad and large iPhones in landscape.
    private var isWide: Bool { widthClass == .regular }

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
            .onChange(of: fields) { clearOutput() }
            .onChange(of: minCharge) { clearOutput() }
            .onChange(of: maxCharge) { clearOutput() }
        }
    }

    private static var paneBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color.clear
        #endif
    }

    private func inputForm(bottomInset: CGFloat) -> some View {
        ScrollViewReader { scroller in
            Form {
                Section {
                    ForEach(fields.indices, id: \.self) { i in
                        row("Peak \(i + 1)", text: $fields[i], prompt: "m/z", tag: i)
                    }
                } header: { Text("Peaks (m/z)") } footer: {
                    Text("Enter neighbouring charge states from lowest to highest m/z, with none skipped. Leave unused boxes empty.")
                }
                Section {
                    row("Minimum", text: $minCharge, prompt: "1", tag: 9)
                    row("Maximum", text: $maxCharge, prompt: "100", tag: 10)
                } header: { Text("Charge of peak 1") }
                if !isWide { output }
                Section {
                    Link("Winkler R. (2010), Rapid Commun. Mass Spectrom. 24:285–294",
                         destination: URL(string: "https://doi.org/10.1002/rcm.4384")!)
                    Link("Original ESIprot source code", destination: URL(string: "https://codeberg.org/LabABI/ESIprot")!)
                    NavigationLink("License (GPLv3)") { LicenseView() }
                } header: { Text("About") } footer: {
                    Text("Unofficial iPhone version of ESIprot 1.1 by Robert Winkler. All calculations happen on this device.")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Hidden while typing, to leave room for the peaks. Done brings it back.
                if focus == nil && !usesSideStrip { actionBar(scroller, bottomInset: bottomInset) }
            }
            .toolbar {
                #if os(iOS)
                if focus == nil && usesSideStrip {
                    // The system moves bottom bar items into the side strip.
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button("Calculate MW", systemImage: "equal") { calculate(scroller) }
                            .buttonStyle(.borderedProminent)
                        Button("Use example peaks", systemImage: "testtube.2") { fields = Self.example }
                        Button("Clear", systemImage: "trash", role: .destructive) { fields = Array(repeating: "", count: 9) }
                            .tint(.red)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Button("Next") { focus = focus.map { min($0 + 1, 10) } }
                    Spacer()
                    Button("Done") { focus = nil }
                }
                #endif
            }
        }
    }

    /// Stays on screen while the form scrolls.
    private func actionBar(_ scroller: ScrollViewProxy, bottomInset: CGFloat) -> some View {
        // Use part of the empty strip around the home indicator, but stay clear of the
        // indicator itself.
        let reclaimed = min(max(bottomInset - 14, 0), 20)
        return HStack(spacing: 8) {
            Button { calculate(scroller) } label: {
                Text("Calculate MW").bold().frame(maxWidth: .infinity).padding(.vertical, 3)
            }
            .buttonStyle(.borderedProminent)
            Button { fields = Self.example } label: {
                Text("Example").padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Use example peaks")
            Button(role: .destructive) { fields = Array(repeating: "", count: 9) } label: {
                Text("Clear").padding(.vertical, 3)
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

    @ViewBuilder private var resultPane: some View {
        if result == nil && problem == nil {
            ContentUnavailableView("No result yet", systemImage: "chart.bar.xaxis",
                                   description: Text("Enter peaks, then tap Calculate MW."))
        } else {
            Form { output }
        }
    }

    @ViewBuilder private var output: some View {
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }.id("output")
        }
        if let result { results(result) }
    }

    private func row(_ title: String, text: Binding<String>, prompt: String, tag: Int) -> some View {
        HStack {
            Text(title)
            TextField(prompt, text: text)
                .multilineTextAlignment(.trailing)
                .focused($focus, equals: tag)
                .accessibilityLabel(title)
                #if os(iOS)
                .keyboardType(tag < 9 ? .decimalPad : .numberPad)
                #endif
        }
    }

    @ViewBuilder private func results(_ r: Deconvolution) -> some View {
        Section("Result") {
            LabeledContent("Molecular weight", value: "\(format(r.mass, 2)) Da").bold()
            LabeledContent("Std. deviation", value: "\(format(r.deviation, 2)) Da")
        }
        .id("output")
        .textSelection(.enabled)
        Section("By peak") {
            ForEach(r.peaks) { p in
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text("m/z \(format(p.mz, 2))"); Spacer(); Text("\(p.charge)+").bold() }
                    HStack { Text("\(format(p.mass, 2)) Da"); Spacer(); Text("error \(format(p.error, 2)) Da") }
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func format(_ value: Double, _ digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)))
    }

    private func clearOutput() { result = nil; problem = nil }

    private func calculate(_ scroller: ScrollViewProxy) {
        focus = nil
        clearOutput()
        do {
            let peaks = try ESIprot.peaks(from: fields)
            guard let low = Int(minCharge), let high = Int(maxCharge) else { throw InputError.chargeRange }
            result = try ESIprot.calculate(peaks, minCharge: low, maxCharge: high)
        } catch {
            problem = (error as? InputError)?.message ?? error.localizedDescription
        }
        guard !isWide else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation { scroller.scrollTo("output", anchor: .top) }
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
