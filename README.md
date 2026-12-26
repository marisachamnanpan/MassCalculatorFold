# ESIprot for iPhone

**Find a protein's molecular weight from its ESI-MS peaks, right on your phone.**

Enter the m/z values of neighbouring charge states. ESIprot works out the charges and the mass, and tells you whether to trust the result. It works offline, and your data stays on your device.

| 🟢 A good result | 🔴 A typo, found | 🔎 A missing peak, found |
|:---:|:---:|:---:|
| <img src="docs/images/good-fit.png" width="230" alt="Six peaks giving 14,178.29 Da, labelled Good fit"> | <img src="docs/images/typo.png" width="230" alt="Peak 3 highlighted, with the value it should be close to"> | <img src="docs/images/missing-peak.png" width="230" alt="A suggestion that a peak is missing near m/z 1,289.93"> |

```mermaid
flowchart LR
  A["Enter or paste<br/>m/z peaks"] --> B["ESIprot finds<br/>the charges"] --> C["Molecular weight<br/>and SD"] --> D["🟢 Good<br/>🟡 Check<br/>🔴 Poor"]
```

**Jump to:** [What it can do](#what-it-can-do) · [Install](#install) · [How to use it](#how-to-use-it) · [Limits to know about](#limits-to-know-about) · [For developers](#for-developers)

## What it can do

| | Feature | Detail |
|---|---|---|
| ⚖️ | **Molecular weight** | Mass and standard deviation (SD), plus the charge, mass and error of each peak |
| 🚦 | **Fit label** | Good, Check or Poor, with a short reason |
| ✏️ | **Typo finder** | Highlights the peak that doesn't match and shows the value expected there |
| 🔎 | **Missing-peak finder** | Suggests where a skipped peak should be |
| 📋 | **Paste a list** | Takes a column or a table from a spreadsheet, sorts it and leaves out an intensity column |
| ⚡ | **Live results** | Updates as you type |
| ↩️ | **Undo** | Brings your peaks back after Paste or Clear |
| 📱 | **Any screen** | iPhone, iPad and iPhone Duo, with dark mode and large text |

**Coming next:**

| | Planned | Status |
|---|---|---|
| 📈 | Error and m/z charts, other possible charges, expected mass | Parts built, not in the app yet |
| 💾 | Saved samples, comparison, CSV export and PDF report | Parts built, not in the app yet |

## Install

ESIprot isn't on the App Store. You install it from a Mac with Xcode.

```mermaid
flowchart LR
  A["1 · Get Xcode"] --> B["2 · Download<br/>the project"] --> C["3 · Set up<br/>signing"] --> D["4 · Run on<br/>your iPhone"]
```

**You need:**

| | |
|---|---|
| 💻 Mac | With Xcode 27.1 or later (tested with 27.3), free from the Mac App Store |
| 📱 iPhone or iPad | iOS or iPadOS 17 or later, and a cable |
| 👤 Apple Account | A free one works |

### 1. Get Xcode

Install Xcode from the Mac App Store and open it once, so it can finish setting up.

### 2. Download the project

In Terminal:

```bash
git clone -b phase-1-trust-and-entry https://github.com/marisachamnanpan/MassCalculatorFold.git
```

```bash
open MassCalculatorFold/ESIprot-iPhone/ESIprot.xcodeproj
```

> The features above are on the `phase-1-trust-and-entry` branch. Once it is merged into `main`, leave out `-b phase-1-trust-and-entry`.

### 3. Set up signing

1. In Xcode, open **Settings**, find the accounts section and add your Apple Account.
2. Select the blue **ESIprot** project, then the **ESIprot** target, then **Signing & Capabilities**.
3. Choose your own **Team**.
4. If Xcode says the bundle identifier isn't available, change it to something unique, such as `com.yourname.esiprot`.

### 4. Run it on your iPhone

1. Connect your iPhone to the Mac and tap **Trust** if asked.
2. Choose your iPhone at the top of the Xcode window and press **Run** (▶).
3. If the iPhone asks for Developer Mode, turn it on in **Settings › Privacy & Security › Developer Mode**. The iPhone restarts.
4. If it says the developer isn't trusted, go to **Settings › General › VPN & Device Management** and trust your account.

**No iPhone to hand?** Choose any iPhone simulator in step 4 instead. You can then skip step 3.

### If something goes wrong

| Problem | Fix |
|---|---|
| The app stops opening after 7 days | Apps signed with a free Apple Account expire. Press **Run** in Xcode again. A paid developer account lasts a year. |
| Xcode reports errors about `toolbarVerticalEdge` or `reservedRegions` | Your Xcode is too old. Update to 27.1 or later. |
| Your iPhone isn't in the list | Unlock it, reconnect the cable and check that Developer Mode is on. |

## How to use it

| Step | Do this |
|:---:|---|
| **1** | Tap **Example** to see how it works, or go straight to your own peaks |
| **2** | Copy your m/z values and tap **Paste**, or type them in. Use neighbouring charge states and don't skip any |
| **3** | Read the mass and the fit label. On a phone they stay at the top; tap them for details |
| **4** | If there's a warning, check the highlighted peak or the suggestion |

**What the labels mean:**

| Label | The peaks | What to do |
|---|---|---|
| 🟢 **Good fit** | Agree closely, and no other charge fits nearly as well | Use the result |
| 🟡 **Check** | Agree less well, are too few, or could have another charge | Check the values or add more peaks |
| 🔴 **Poor fit** | Disagree | Don't use the mass. Look for a typo or a missing peak |

**Try it:** `1091.7, 1182.5, 1290.0, 1418.8, 1576.3, 1773.3` gives **14,178.29 Da**, SD 0.57 Da, charges 13+ to 8+.

If you type a number like `1,091`, the app asks whether you mean 1091 or 1.091.

## Limits to know about

| ⚠️ | |
|---|---|
| **The fit limits are starting values** | They come from simulated data and haven't been checked on real samples yet. |
| **Good doesn't mean calibrated** | It means the peaks agree with each other. It can't detect a badly calibrated instrument. |
| **Large proteins are harder** | Around 150 kDa, most results say Check because the charge is often uncertain. |
| **Peaks only** | It doesn't read raw instrument files or whole spectra. The most it takes is 100 peaks. |
| **Nothing is saved yet** | Your peaks are gone when the app closes. |

## For developers

```
ESIprot
├─ ESIprot-iPhone/ESIprot/
│  ├─ Deconvolution.swift       original ESIprot 1.1 calculation
│  ├─ FitJudge.swift            fit label and suggestions
│  ├─ massspecjudgment.json     the limits, editable without changing code
│  ├─ PeakParser.swift          reads typed and pasted numbers
│  ├─ Evaluation.swift          turns input into results and messages
│  └─ ContentView.swift         the screen
├─ ESIprot-web/                 older web version, without the new features
├─ tests/                       calculation checks
└─ docs/PLAN.md                 plan, limits and test values
```

Check the calculations on a Mac, without a simulator:

```bash
sh tests/run.sh
```

To change what counts as Good, Check or Poor, edit [massspecjudgment.json](ESIprot-iPhone/ESIprot/massspecjudgment.json) and build the app again. The [plan](docs/PLAN.md#proposed-limits) explains each value and how it was chosen.

## Credits and license

An unofficial iPhone version of **ESIprot 1.1** by Robert Winkler. The fit labels and suggestions are additions and aren't part of the original.

- Winkler R. (2010), *Rapid Commun. Mass Spectrom.* 24:285–294: [paper](https://doi.org/10.1002/rcm.4384)
- [Original source code](https://codeberg.org/LabABI/ESIprot)
- License: [GPLv3](ESIprot-iPhone/ESIprot/GPLv3.txt)
