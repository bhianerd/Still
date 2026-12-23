#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
swiftc Shared/Detector.swift Shared/Registration.swift Tests/main.swift -o "$temp/check"
"$temp/check"
