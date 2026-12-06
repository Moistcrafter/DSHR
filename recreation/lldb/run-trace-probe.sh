#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
simulator="${SIM:-64A86C9F-43BB-4879-97AD-AE2208A7DC11}"
exec xcrun simctl launch --terminate-running-process "$simulator" \
  local.sloplang.TraceProbe "${@:--traceExit}"
