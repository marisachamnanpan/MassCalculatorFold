# ESIprot: UX and UI improvement plan

ESIprot calculates a protein's molecular weight from ESI-MS peaks (m/z). It works offline, as a web app and an iPhone app. For what the app does and how to install it, see the [README](../README.md).

> **Status (iPhone app)**
>
> | Phase | Status | Branch |
> |---|---|---|
> | 1 | ✅ Built. The limits still need checking on real samples | `phase-1-trust-and-entry` |
> | 2 | 🧩 Charts and calculations built, not on the screen yet | `phase-2-see-the-data` |
> | 3 | 🧩 Saving, export and report built, not on the screen yet | `phase-3-save-and-share` |
>
> The web app has none of this yet.

## The plan at a glance

```mermaid
flowchart LR
  P1["<b>Phase 1</b><br/>Trust and easy entry"] --> P2["<b>Phase 2</b><br/>See the data"] --> P3["<b>Phase 3</b><br/>Save and share"]
```

Build each phase in the iPhone app first. The web app is not a priority for now.

## Why change it?

Before Phase 1, a wrong result looked the same as a right one, and it still does in the web app:

| Input | Result | SD | Warning shown |
|---|---|---|---|
| ✅ Example peaks | 14,178.29 Da | 0.57 | Not needed |
| ❌ One peak left out (1290.0) | **10,908.70 Da** | 297.25 | None |
| ❌ Typo (1299 instead of 1290.0) | 14,194.79 Da | 40.73 | None |

Other friction in the web app: one box per peak, a maximum of nine peaks, no pasting of lists, no automatic sorting, and no charts, export or history.

## Target layout

```
Sample: Sample A                      [Paste] [Example]
┌ Peaks ───────────────┐ ┌ Result ───────────────────┐
│ 1  1091.7   13+   ✓  │ │ 14,178.29 Da   SD 0.57    │
│ 2  1182.5   12+   ✓  │ │ ✓ Good fit · 6 peaks      │
│ 3  1290.0   11+   ✓  │ │ [Copy] [Export]           │
│ + Add peak           │ ├ Error by peak (chart) ────┤
│ ▸ Charge range 1–100 │ │ ▸ Other possible charges  │
└──────────────────────┘ └───────────────────────────┘
```

On a phone, keep the mass and fit label visible while peaks are edited.

## Phase 1: Trust and easy entry

| ☐ | Task | Done when |
|---|---|---|
| ✅ | **1.0 Settings file** | The iPhone app reads its limits from [`massspecjudgment.json`](#settings-file-task-10), with no limits written in the code. The web app follows later |
| ✅ | **1.1 Fit label** | Every result shows Good, Check or Poor using the [proposed limits](#proposed-limits), with a short reason, and words and an icon as well as colour |
| ✅ | **1.2 Worst-fitting peak** | The typo test points to peak 3 |
| ✅ | **1.3 Missing-peak warning** | The left-out peak test suggests a peak near m/z 1290 |
| ✅ | **1.4 Paste a column** | A pasted list fills the peaks and is sorted from low to high |
| ✅ | **1.5 Add peak button** | Starts with a few rows and allows more than nine |
| ✅ | **1.6 Live results** | Results update while typing, and errors appear beside the relevant box |

## Phase 2: See the data

| ☐ | Task | Done when |
|---|---|---|
| ☐ | **2.1 Error chart** | Each peak's error is plotted around zero |
| ☐ | **2.2 m/z chart** | Peaks have charge labels, expected neighbours are marked, and selecting a peak highlights its table row |
| ☐ | **2.3 Next-best charges** | Alternatives are listed with mass and SD |
| ☐ | **2.4 Expected mass** | The difference is shown in Da and ppm |
| ☐ | **2.5 Exclude a peak** | The peak is ignored but keeps its charge position |

Example for 2.3. The large gap between first and second place is strong evidence for 13+:

```
Charge of peak 1    SD (Da)
13+  ▏                0.57   ← best
14+  █████          254.51
12+  █████          254.99
15+  ██████████     509.26
```

## Phase 3: Save and share

| ☐ | Task | Done when |
|---|---|---|
| ☐ | **3.1 Samples and history** | Results can be named, annotated, saved and reopened on the device |
| ☐ | **3.2 Copy and export** | Results can be copied, saved as CSV and printed on one page |
| ☐ | **3.3 Compare samples** | Several samples appear side by side |

**Out of scope for now:** raw instrument files and full spectrum deconvolution.

## Where to work

| Part | Web | iPhone |
|---|---|---|
| Calculation | [calc.js](../ESIprot-web/calc.js) | [Deconvolution.swift](../ESIprot-iPhone/ESIprot/Deconvolution.swift) |
| Screen and behaviour | [index.html](../ESIprot-web/index.html), [app.js](../ESIprot-web/app.js) | [ContentView.swift](../ESIprot-iPhone/ESIprot/ContentView.swift) |
| Styling | [style.css](../ESIprot-web/style.css) | In `ContentView.swift` |
| Limits | Not yet | [massspecjudgment.json](../ESIprot-iPhone/ESIprot/massspecjudgment.json) |
| Fit label and suggestions | Not yet | [FitJudge.swift](../ESIprot-iPhone/ESIprot/FitJudge.swift) |
| Reading typed and pasted peaks | In `calc.js`, one value per box | [PeakParser.swift](../ESIprot-iPhone/ESIprot/PeakParser.swift), [Evaluation.swift](../ESIprot-iPhone/ESIprot/Evaluation.swift) |
| Offline support | [sw.js](../ESIprot-web/sw.js) | Built in |

To run the web app, use this command from the project folder, then open <http://localhost:8000>:

```bash
python3 -m http.server 8000 --directory ESIprot-web
```

For iPhone, open `ESIprot-iPhone/ESIprot.xcodeproj` in Xcode. To check the iPhone calculations on a Mac without a simulator, run this from the project folder:

```bash
sh tests/run.sh
```

## Watch out for

| ⚠️ | Detail |
|---|---|
| **Offline cache** | Change the `CACHE` version in `sw.js` whenever a web file changes, and add new files to `FILES`. Otherwise users keep the old version. |
| **Content security policy** | `index.html` only allows files from the app itself. Inline scripts, inline `style` attributes and chart libraries from a CDN are blocked. |
| **Saved inputs** | `app.js` ignores saved values if the number of boxes changes. Task 1.5 needs a new saved format that can still read the old one. |
| **Charge position** | `calculate()` assumes each peak has one charge less than the one before. Simply removing a peak from the list gives the wrong mass. |
| **Number formats** | A comma is currently read as a decimal (`1091,7`), so `1,091.7` is rejected. See the [proposed comma rule](#commas-in-numbers-task-14). |
| **Two platforms** | The calculation exists in both JavaScript and Swift. Keep the results the same. |
| **Original method** | Keep the ESIprot 1.1 calculation unchanged. Show additions, such as missing-peak detection, as suggestions. |

## Test values

Charge range 1–100. The first three rows are what the app gives today; the last two are targets for new features.

| Test | Peaks (m/z) | Expected |
|---|---|---|
| Example | 1091.7, 1182.5, 1290.0, 1418.8, 1576.3, 1773.3 | 14,178.29 Da, SD 0.57, charges 13+ to 8+ |
| Peak left out | Example without 1290.0 | 10,908.70 Da, SD 297.25 (wrong, should trigger a warning) |
| Typo | Example with 1299 instead of 1290.0 | 14,194.79 Da, SD 40.73 (should trigger a warning) |
| Missing-peak search (1.3) | Example without 1290.0, allowing one gap | 14,178.16 Da, SD 0.53, missing peak at m/z 1289.93 |
| Exclude a peak (2.5) | Typo set with peak 3 excluded, charge position kept | 14,178.16 Da, SD 0.53 |

**Missing-peak search needs enough peaks.** With only the first two example peaks, allowing a gap gives a convincing but wrong answer: 28,356.92 Da with SD 1.55. See the [proposed minimum](#missing-peak-search-task-13).

## Proposed limits

> **Starting values, not validated on real samples.** They come from simulated data. Check them against proteins of known mass before release.

### Settings file (task 1.0)

Keep the limits in `massspecjudgment.json`, so they can be changed without editing the code. The iPhone app has it in its `ESIprot` folder, with these values:

```json
{
  "version": 1,
  "status": "Starting values from simulations, not validated on real samples",
  "fitLabel": {
    "goodMaxPpm": 100,
    "checkMaxPpm": 500,
    "goodMinPeaks": 3,
    "goodMinNextBestRatio": 5
  },
  "missingPeak": {
    "minPeaks": 3,
    "maxPpm": 100,
    "minImprovementRatio": 5
  },
  "worstPeak": {
    "minPeaks": 4,
    "maxPpm": 100,
    "minImprovementRatio": 5
  }
}
```

```mermaid
flowchart LR
  J["massspecjudgment.json"] --> W["Web app"] --> L["Good / Check / Poor<br/>and missing-peak warning"]
  J --> I["iPhone app"] --> L
```

| Rule | Detail |
|---|---|
| **Same values in both apps** | Once the web app uses the limits too, it needs its own copy. Add a check that the two files are identical. |
| **Web** | Load it with `fetch`. Add it to `FILES` in `sw.js`, and change the `CACHE` version whenever a limit changes. |
| **iPhone** | Put it in the `ESIprot` folder, which Xcode bundles automatically. A changed limit needs a new build of the app. |
| **Check it on load** | All values must be positive numbers, and `goodMaxPpm` must be lower than `checkMaxPpm`. |
| **If it's missing or invalid** | Still show the mass and SD, but replace the label with "Fit limits unavailable". Don't quietly use other values. |
| **Traceable results** | Show the limits used in reports (task 3.2), so old results can still be understood. |

Keep the ESIprot 1.1 calculation values, such as the proton mass and the 1000 Da cut-off, in the code. They belong to the original method and aren't judgement calls. The comma rule also stays in the code.

The sections below explain what each value does.

### Fit label (task 1.1)

Use the SD relative to the mass: `ppm = SD / mass × 1,000,000`. A fixed Da limit would not suit both small and large proteins.

| Label | SD ÷ mass | Also needs |
|---|---|---|
| 🟢 **Good** | 100 ppm or less | At least 3 peaks, **and** the next-best charge has an SD at least 5× larger |
| 🟡 **Check** | Over 100, up to 500 ppm | Also used when a result is 100 ppm or less but fails either safety check |
| 🔴 **Poor** | Over 500 ppm | Nothing else |

| Protein | 🟢 Good up to | 🔴 Poor above |
|---|---|---|
| 14 kDa | 1.4 Da | 7 Da |
| 66 kDa | 6.6 Da | 33 Da |
| 150 kDa | 15 Da | 75 Da |

Expected labels for the example data:

| Input | SD ÷ mass | Label |
|---|---|---|
| Example peaks | 40 ppm | 🟢 Good |
| Small typo (1290.5 instead of 1290.0) | 183 ppm | 🟡 Check |
| Large typo (1299 instead of 1290.0) | 2,869 ppm | 🔴 Poor |
| 1290.0 left out | 27,248 ppm | 🔴 Poor |

### Missing-peak search (task 1.3)

Suggest a missing peak only when all of these are true:

- at least 3 peaks were entered
- the peaks don't already agree to within `goodMaxPpm`
- allowing one gap brings the SD to 100 ppm or less
- allowing one gap makes the SD at least 5× smaller

### Worst-fitting peak (task 1.2)

Point to one peak as a likely typo only when the peaks don't already agree to within `goodMaxPpm`, no missing peak was found, and leaving that peak out, with its charge position kept, meets the `worstPeak` limits. With only 3 peaks, two would remain, which is too few to say which one is wrong.

### Commas in numbers (task 1.4)

| Input | Read as |
|---|---|
| `1091,7` | 1091.7 (decimal comma) |
| `1,091.7` | 1091.7 (thousands comma) |
| `1,091` | Unclear, so ask the user |

### How the limits were tested

2,000 simulations for each combination of protein size (about 14, 30, 66 and 150 kDa), peak count (2, 3, 4 and 6) and m/z noise (20 and 50 ppm), with m/z rounded to one decimal.

| Situation | Result |
|---|---|
| Typo of 1–10 m/z | Never labelled Good |
| Peak left out, 3 or more entered | Always Poor |
| Clean data, 14–30 kDa, 3 or more peaks | Good at least 95% of the time |
| Clean data, 66 kDa, 3 or more peaks | Good 53–100% of the time; more peaks help |
| Clean data, 150 kDa | Mostly Check, because the charge is often ambiguous |
| Wrong charge labelled Good | At most 4%, at 150 kDa with 3 peaks |
| False missing-peak suggestion | None with 3 or more peaks; up to 6% with 2 |

**What the label can't tell you:** Good means the peaks agree with each other. It can't detect a badly calibrated instrument.

### Before release

- [ ] Check the limits against several proteins of known mass, measured on the instruments people will use.
- [ ] Have someone with mass spectrometry experience approve the final values, then update `status` in the settings file.

## Ideas borrowed from similar tools

| Tool | Idea |
|---|---|
| [UniDec](https://github.com/michaelmarty/UniDec) | Quality scores, alternative matches, clipboard input |
| [NaViA](https://pmc.ncbi.nlm.nih.gov/articles/PMC8665753) | Highlighting expected neighbouring peaks, saved sessions |
| [BioPharma Finder](https://docs.thermofisher.com/r/BioPharma-Finder-5.2-Intact-Mass-Analysis-User-Guide/1201696011v2) | Spectrum, results and report together |

## Credits and license

Unofficial web and iPhone versions of ESIprot 1.1 by Robert Winkler: [paper](https://doi.org/10.1002/rcm.4384), [original source](https://codeberg.org/LabABI/ESIprot). Licensed under [GPLv3](../ESIprot-web/LICENSE.txt).
