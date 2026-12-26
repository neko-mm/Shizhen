#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
swiftc Sources/{App,Login,Parts,Queue,Panel,Titles}.swift tests/Smoke.swift -o work/smoke
work/smoke "$@"
python3 -B tests/helpers.py
