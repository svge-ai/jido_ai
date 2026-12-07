# This fork

This repository is a fork of [agentjido/jido_ai](https://github.com/agentjido/jido_ai). It has two long-lived branches:

- `main` mirrors upstream's `main` untouched. It carries no commit of ours and is only ever fast-forwarded from agentjido/jido_ai, by `.github/workflows/svge-sync-upstream-main.yml` (daily, or by hand).
- `svge-main`, the default branch, is upstream's `main` at the point we pin plus the fix and the additions below, as small commits on top. Projects that use this fork pin a commit on `svge-main`.

A change offered upstream goes in a pull request from a topic branch cut from upstream's `main`.

## The fix

**fix(react): stop the runner when the stream's owner exits.** The ReAct coordinator is not linked to the process consuming its event stream, and it stops only on the cancel that the stream's cleanup sends when the stream halts. When the consumer exits without halting (for example a process killed at a timeout), the coordinator finishes the LLM call in flight, runs the tools and calls the LLM again until its loop ends. With the fix the coordinator monitors the stream's owner and treats its exit as a cancel, checked before each LLM step and before each tool round. The LLM request in flight is not interrupted.

The run ends on its own at `max_iterations` either way, so this is not a permanent process leak; what the fix prevents is further LLM calls and tool calls after the caller has gone. A caller that needs the in-flight request stopped at a deadline can already use `stream_timeout_ms`.

`test/jido_ai/react/runner_owner_exit_test.exs` fails without the fix ("the runner called the LLM again after its owner exited") and passes with it.

## A2UI card tools

**feat(a2ui): card tools, the action signal and a live-cards transformer.** Three small additions for agents that show a person [A2UI](https://a2ui.org) cards, with no dependency on any A2UI implementation:

- `Jido.AI.A2UI.Tool`: a `use` macro for a card tool. The model calls it with content only; the tool builds the card's messages from a fixed layout (`build/2`), a validator module (`Jido.AI.A2UI.Validator`, one callback, the host's) checks them, and `context[:a2ui_emit]` hands them to whatever shows them. A refusal at any step is answered to the model as data (`%{"a2ui" => "refused", "errors" => [...]}`), so it fixes its call in its next turn; success answers `%{"a2ui" => "shown", ...}`. `awaiting_person?/1` lets a stream consumer end the turn when a card is shown, so no model call waits through a person's thinking time.
- `Jido.AI.Signal.A2UIAction` (`ai.a2ui.action`) and `Jido.AI.A2UI.Signals`: a tap on a card as a signal, and its answer as the next user turn in words ("Answered 'How often?': Three times a week").
- `Jido.AI.A2UI.LiveCards`: a ReAct request transformer that lists the conversation's cards (open, answered, cancelled) as a system note before each turn, from `context[:a2ui_cards]`.

Tests: `test/jido_ai/a2ui/`. To be offered upstream from a topic branch cut from upstream's `main`: `feat/a2ui-card-tools-upstream` holds it.

*7 Dec 2026:* held back, not offered upstream yet. It goes upstream once it has run in production for a while, rebased on upstream's `main` as it is then.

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
