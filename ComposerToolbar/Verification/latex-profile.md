# LaTeX loading profile

The `Hi` chat in the real DSH gateway was opened on the iOS 27.3 simulator
(`64A86C9F-43BB-4879-97AD-AE2208A7DC11`) using a Debug build. A 25-second
Time Profiler recording (`/tmp/sloplang-hi-before.trace`) reported seven
main-thread microhangs/hangs, with a maximum of 1.20 seconds. Its longest
sampled hang spent 192 ms creating `WKWebView` from
`DSHDisplayKaTeX.makeUIView`; each formula owns a separate web view.

Changing the transcript and Markdown stacks to lazy stacks was measured in a
second run (`/tmp/sloplang-hi-after.trace`): it still reported two hangs, the
longest 1.23 seconds, with 160 ms sampled inside `WKWebView.init`. That change
was reverted because it did not resolve the stall and might change scroll
geometry. The next fix needs to reduce the number of web views, while retaining
the requested math selection, streaming, sizing and scroll behavior.
