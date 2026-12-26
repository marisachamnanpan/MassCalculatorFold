// JavaScript port of the calculation in ESIprot 1.1 by Robert Winkler (GPLv3).
// https://codeberg.org/LabABI/ESIprot
"use strict";
const ESIprot = {
  // Hydrogen atomic weight minus the electron mass, as in ESIprot 1.1.
  PROTON: 1.00794 - 0.0005485799,

  number(text) {
    const t = text.trim().replace(",", ".");
    return /^(\d+\.?\d*|\.\d+)$/.test(t) ? Number(t) : NaN;
  },

  peaks(fields) {
    const values = [];
    let empty = false;
    fields.forEach((field, i) => {
      if (field.trim() === "") { empty = true; return; }
      const v = ESIprot.number(field);
      if (!Number.isFinite(v)) throw new Error(`Peak ${i + 1} isn't a valid m/z value.`);
      if (v === 0) { empty = true; return; }
      if (empty) throw new Error("Fill the peaks in order, without leaving an empty box between them.");
      values.push(v);
    });
    return values;
  },

  // min..max is the charge tried for the first (lowest m/z) peak; each following peak carries one less.
  calculate(mz, min = 1, max = 100) {
    if (mz.length < 2) throw new Error("Enter at least two peaks.");
    if (mz.some((v, i) => i > 0 && v <= mz[i - 1])) throw new Error("Enter the peaks from lowest to highest m/z.");
    if (!Number.isInteger(min) || !Number.isInteger(max) || min < 1 || max > 1000 || min > max)
      throw new Error("Charges must be whole numbers from 1 to 1000, with the minimum no higher than the maximum.");
    let best = null;
    for (let first = Math.max(min, mz.length); first <= max; first++) {
      const masses = mz.map((v, i) => (v - ESIprot.PROTON) * (first - i));
      const mean = masses.reduce((a, b) => a + b, 0) / masses.length;
      const squares = masses.reduce((a, m) => a + (m - mean) ** 2, 0);
      const deviation = Math.sqrt(squares / (masses.length - 1));
      // ESIprot only accepts solutions below 1000 Da.
      if (deviation < (best ? best.deviation : 1000))
        best = { mass: mean, deviation, peaks: mz.map((v, i) => ({ mz: v, charge: first - i, mass: masses[i], error: masses[i] - mean })) };
    }
    if (!best) throw new Error("No matching charge states found. Check the peaks and the charge range.");
    return best;
  }
};
