# This fork

This repository is a fork of [agentjido/jido_ai](https://github.com/agentjido/jido_ai). It has two long-lived branches:

- `main` mirrors upstream's `main` untouched. It carries no commit of ours and is only ever fast-forwarded from agentjido/jido_ai, by `.github/workflows/svge-sync-upstream-main.yml` (daily, or by hand).
- `svge-main`, the default branch, is upstream's `main` at the point we pin plus the fix and the additions below, as small commits on top. Projects that use this fork pin a commit on `svge-main`.

A change offered upstream goes in a pull request from a topic branch cut from upstream's `main`.

## The fix

**fix(react): stop the runner when the stream's owner exits.** The ReAct coordinator is not linked to the process consuming its event stream, and it stops only on the cancel that the stream's cleanup sends when the stream halts. When the consumer exits without halting (for example a process killed at a timeout), the coordinator finishes the LLM call in flight, runs the tools and calls the LLM again until its loop ends. With the fix the coordinator monitors the stream's owner and treats its exit as a cancel, checked before each LLM step and before each tool round. The LLM request in flight is not interrupted.

The run ends on its own at `max_iterations` either way, so this is not a permanent process leak; what the fix prevents is further LLM calls and tool calls after the caller has gone. A caller that needs the in-flight request stopped at a deadline can already use `stream_timeout_ms`.

`test/jido_ai/react/runner_owner_exit_test.exs` fails without the fix ("the runner called the LLM again after its owner exited") and passes with it.

## A2UI tool integration

`Jido.AI.A2UI.Tool.emit/4` gives a tool's ordered [A2UI](https://a2ui.org) messages to a host validator, then to a host emitter. `Jido.AI.A2UI.Validator` defines the validation callback. The host supplies the catalog, validation context and transport. Both callbacks' errors stay with the caller.

`Jido.AI.Signal.A2UIAction` (`ai.a2ui.action`) maps the A2UI v1.0 renderer action fields to a typed Jido signal. Use `from_message/1` with an action envelope that has passed wire schema validation.

Tests: `test/jido_ai/a2ui/`. This integration has not been offered upstream.

## Moving to a later upstream point

```sh
git remote add upstream https://github.com/agentjido/jido_ai.git   # once
git fetch upstream --tags
git switch svge-main
git rebase <new upstream release tag or commit>
mix deps.get
mix test test/jido_ai/react/runner_owner_exit_test.exs
mix test
```

The rebased `svge-main` is force-pushed once its tests pass. Before that, tag the old head (for example `svge-2026-12-01`), so a project that pins it can still fetch it until the project moves its pin.

If upstream has fixed the same behaviour, the test passes without the fix commit, and the fork can drop it and follow upstream.
