# ChatKit probe

This project wraps the retained simulator-only `TraceProbe.m`. It launches the
reference ChatKit scene with an empty simulated conversation so controller,
transcript, and composer initialization can be observed in LLDB.

Build and run with XcodeGen and Xcode 27.3. `SIM` defaults to the single
`Recreation Verify` simulator (`64A86C9F-43BB-4879-97AD-AE2208A7DC11`):

```sh
./scripts/build-simulator.sh
./scripts/run-simulator.sh -seedProbeMessage
```

Set `SIM` to another existing simulator identifier when needed. Build output is
written to `recreation/build-probe`.

To exercise the native send animation in the simulated conversation, build the
probe and opt in at launch:

```sh
./lldb/build-trace-probe.sh
SIMCTL_CHILD_TRACE_PROBE_ENABLE_SEND_ANIMATION=1 ./lldb/run-trace-probe.sh -seedProbeMessage
```

The flag keeps the simulated conversation open on send. ChatKit still evaluates
the remaining throw conditions and runs its own animator. The flag applies only
to TraceProbe.

The LLDB capture script is `lldb/trace-init.sh`. Pass an output path as its
first argument; later arguments are passed to the app. Add `-seedProbeMessage`
to initialize one real ChatKit transcript bubble. The simulator is selected
with `SIM` and defaults to the reference simulator above.
