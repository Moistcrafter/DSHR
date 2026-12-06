"""LLDB breakpoint callback: log every ChatKit method entry and continue.

Loaded by trace-init.lldb. Returning False tells LLDB to auto-continue after a
breakpoint hit, producing an ordered entry trace in the captured stdout.
"""

_STACK_METHODS = (
    "-[CKMessagesController showConversation:",
    "-[CKChatController initWithConversation:",
    "-[CKCoreChatController initWithConversation:",
    "-[CKTranscriptCollectionViewController initWithConversation:",
    "-[CKTranscriptCollectionView initWithFrame:",
    "-[CKTranscriptBalloonCell ",
    "-[CKTextBalloonView initWithFrame:",
    "-[CKColoredBalloonView initWithFrame:",
    "-[CKBalloonView initWithFrame:",
    "-[CKBalloonTextView ",
    "-[CKMessageEntryView initWithFrame:",
    "-[CKChatController loadView]",
    "-[CKCoreChatController loadView]",
    "-[CKTranscriptCollectionViewController loadView]",
)


def _log_stack(frame, name):
    thread = frame.GetThread()
    print("TRACE_STACK_BEGIN " + name, flush=True)
    for index in range(min(thread.GetNumFrames(), 20)):
        caller = thread.GetFrameAtIndex(index)
        function = caller.GetFunctionName() or "<unsymbolicated>"
        module = caller.GetModule().GetFileSpec().GetFilename() or "<unknown>"
        print("TRACE_FRAME %02d %s %s" % (index, module, function), flush=True)
    print("TRACE_STACK_END " + name, flush=True)


def on_hit(frame, bp_loc, internal_dict):
    name = frame.GetFunctionName()
    if name:
        print("TRACE_ENTRY " + name, flush=True)
        if name.startswith(_STACK_METHODS):
            _log_stack(frame, name)
    return False


def on_construct(frame, bp_loc, internal_dict):
    name = frame.GetFunctionName()
    if name:
        print("TRACE_CTOR " + name, flush=True)
    return False
