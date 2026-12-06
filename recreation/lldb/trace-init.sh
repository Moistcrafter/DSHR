#!/bin/bash
set -euo pipefail
script_dir="$(cd "$(dirname "$0")" && pwd)"
if [[ $# -gt 0 ]]; then out="$1"; shift; else out="${script_dir}/../evidence/runtime/chatkit-entry-trace.log"; fi
if [[ "${out}" != /* ]]; then out="$(pwd)/${out}"; fi
cd "${script_dir}"
simulator="${SIM:-64A86C9F-43BB-4879-97AD-AE2208A7DC11}"
bundle=local.sloplang.TraceProbe
modules=(CKMessagesController CKNavigationController CKConversationListCollectionViewController CKChatController CKCoreChatController CKTranscriptCollectionViewController CKTranscriptCollectionView CKTranscriptBalloonCell CKTranscriptStatusCell CKTranscriptLabelCell CKTranscriptMultilineLabelCell CKTextBalloonView CKColoredBalloonView CKBalloonView CKBalloonTextView CKChatInputController CKComposition CKConversation CKMessageEntryViewContainerView CKMessageEntryView CKMessageEntryViewButtonContainerView CKGlassSendMenuButton CKMessageEntryClipView CKMessageEntryContentView CKMessageEntryRichTextView CKGlassSendButton CKEntryViewButton CKProgressView)

xcrun simctl terminate "$simulator" "$bundle" >/dev/null 2>&1 || true
xcrun simctl launch "$simulator" "$bundle" -traceDelay 8 -traceExit "$@" >/dev/null 2>&1
sleep 1
pid=$(xcrun simctl spawn "$simulator" launchctl list 2>/dev/null | grep TraceProbe | awk '{print $1}')
[[ -n "$pid" ]] || { echo "TraceProbe did not launch" >&2; exit 1; }

lldb_file=$(mktemp /tmp/trace-init.XXXXXX)
{
  echo "command script import \"$(pwd)/trace_chatkit.py\""
  id=1
  for module in "${modules[@]}"; do
    echo "breakpoint set -r '^-\\[$module '"
    echo "breakpoint command add -s python -F trace_chatkit.on_hit $id"
    id=$((id + 1))
  done
  echo 'continue'
  echo 'detach'
  echo 'quit'
} > "$lldb_file"

mkdir -p "$(dirname "$out")"
timeout 240 lldb --batch -p "$pid" -s "$lldb_file" > "$out" 2>&1 || true
echo "wrote $out"
grep -c '^TRACE_ENTRY' "$out" || true
grep '^TRACE_ENTRY' "$out" | sed 's/^TRACE_ENTRY //' | sort | uniq -c | sort -rn | sed -n '1,30p'
