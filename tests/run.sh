#!/bin/sh
# Checks the calculations on this Mac, without a simulator. Run from the project folder: sh tests/run.sh
set -e
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
app=ESIprot-iPhone/ESIprot
swiftc $app/Deconvolution.swift $app/FitJudge.swift $app/PeakParser.swift $app/Evaluation.swift tests/phase1/main.swift -o "$out/phase1"
"$out/phase1"
