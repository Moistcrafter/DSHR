#!/usr/bin/env bash
# Build ChatKitProbe for the iOS Simulator (arm64).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
RECREATION="${ROOT}/recreation"
XCODEGEN="${XCODEGEN:-/opt/homebrew/bin/xcodegen}"
SIMULATOR="${SIM:-64A86C9F-43BB-4879-97AD-AE2208A7DC11}"
BUILD_DIR="${BUILD_DIR:-${RECREATION}/build-probe}"

command -v "${XCODEGEN}" >/dev/null 2>&1 || XCODEGEN="$(command -v xcodegen)"
[[ -n "${XCODEGEN}" ]] || { echo "error: xcodegen not found" >&2; exit 1; }

cd "${RECREATION}"
"${XCODEGEN}" generate --spec "${RECREATION}/ProbeProject.yml"

UDID="$(xcrun simctl list devices available | grep -F "${SIMULATOR}" | head -1 | awk -F"[()]" '{print $2}')"
[[ -n "${UDID}" ]] || { echo "error: simulator not found" >&2; exit 1; }

xcodebuild \
  -project "${RECREATION}/ChatKitProbe.xcodeproj" \
  -scheme ChatKitProbe \
  -destination "platform=iOS Simulator,id=${UDID}" \
  -configuration Debug \
  -derivedDataPath "${BUILD_DIR}" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  build

echo "Built: ${BUILD_DIR}/Build/Products/Debug-iphonesimulator/TraceProbe.app"
