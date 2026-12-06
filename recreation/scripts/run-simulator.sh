#!/usr/bin/env bash
# Install and launch TraceProbe on the iOS Simulator.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RECREATION="$(cd "${SCRIPT_DIR}/../.." && pwd)/recreation"
SIMULATOR="${SIM:-64A86C9F-43BB-4879-97AD-AE2208A7DC11}"
BUILD_DIR="${BUILD_DIR:-${RECREATION}/build-probe}"
BUNDLE=local.sloplang.TraceProbe

UDID="$(xcrun simctl list devices available | grep -F "${SIMULATOR}" | head -1 | awk -F"[()]" '{print $2}')"
[[ -n "${UDID}" ]] || { echo "error: simulator not found" >&2; exit 1; }

[[ -d "${BUILD_DIR}/Build/Products/Debug-iphonesimulator/TraceProbe.app" ]] || "${SCRIPT_DIR}/build-simulator.sh"

xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
xcrun simctl install "${UDID}" "${BUILD_DIR}/Build/Products/Debug-iphonesimulator/TraceProbe.app"
exec xcrun simctl launch --terminate-running-process "${UDID}" "${BUNDLE}" "$@"
