# Resource limits for an interactive session

Imagine a playground that accepts ten submissions per session and displays up
to 256 bytes per result. What should happen if a submission assigns a variable
but the reply is too large to display?

[This example](session_limits.exs) counts the attempt and keeps the last
accepted bindings. It uses the public `Dune.Session` API. The limits are
illustrative. **Dune offers [best-effort isolation](../README.md#security-guarantees).
Run this walkthrough with the sample inputs on a development machine.**

## Try it

From the repository root, run `iex -S mix` and paste the following.

```elixir
Code.require_file("examples/session_limits.exs")
alias Example.SessionLimits, as: Limits

{{:ok, "2", ""}, state} = Limits.step(Limits.new(), "x = 2")
{{:error, :invalid_output}, state} = Limits.step(state, ~s|x = String.duplicate("a", 300)|)
{{:ok, "3", ""}, _state} = Limits.step(state, "x + 1")
```

Run `mix test test/session_limits_example_test.exs` to check the boundaries.

## What the application controls

- **Input.** The example accepts valid UTF-8 up to 1,024 bytes. Apply a limit
  while reading the request too. Dune's `max_length` counts graphemes during
  string evaluation, so it serves a different purpose.
- **Policy.** The worker supplies the same allowlist and timeouts on every
  call. Only the source comes from the client. A formula editor could use a
  [custom allowlist](../lib/dune/allowlist.ex) with fewer operations.
- **State.** One owner processes submissions in order and always replaces
  its state with the returned state, even on error. After ten attempts the
  example returns `:expired` in place of the session. Discard old copies.
  Keeping earlier bindings cannot undo work or external effects.
- **Reply.** The first element of the return value is the reply. Success
  includes only inspected text and captured output, together at most 256
  bytes. Failure returns a reason code. Keep the second element private.
  Escape text for the display context and limit the encoded response too.

## What still needs an outer boundary

Dune has already captured output and formatted the result when the example
checks their size. This check limits returned text. It cannot limit peak
allocation or the size of bindings retained between calls. A capture-time
limit would need to count writes before buffering and account separately
for diagnostics and final formatting.

The parser and evaluator have separate timeouts. The input length check,
sanitization and final result processing also take time. The evaluator's
[heap limit](https://www.erlang.org/doc/apps/erts/erlang.html#process_flag/2)
is in words, is checked at garbage collection, and uses the VM's setting
for shared binaries. Other processes have their own memory use.

For a public service, consider a disposable worker in an isolated OS
environment with a dedicated BEAM instance. The example only illustrates
session handling inside that worker.

1. Authenticate requests and bound request size, queue length and concurrency
   before dispatch. Keep one worker per active session with an idle expiry.
2. Give the worker no application credentials, cluster membership or network
   access. Restrict filesystem access and set CPU and memory limits outside
   the worker.
3. Enforce a total deadline from the caller. On timeout or worker loss,
   discard the session and terminate the worker. Accept only a size-limited,
   validated reply with a fixed schema. Keep BEAM terms and raw values local.

See the [EEF sandboxing guidance](https://security.erlef.org/secure_coding_and_deployment_hardening/sandboxing.html)
for the security implications of sharing a VM.
