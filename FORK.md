# This fork

This repository tracks [agentjido/jido_ai](https://github.com/agentjido/jido_ai) and carries one fix on top of it, on the branch `fix/react-runner-owner-exit`.

## The fix

**fix(react): stop the runner when the stream's owner exits.** The ReAct coordinator is not linked to the process consuming its event stream, and it stops only on the cancel that the stream's cleanup sends when the stream halts. When the consumer exits without halting (for example a process killed at a timeout), the coordinator finishes the LLM call in flight, runs the tools and calls the LLM again until its loop ends. With the fix the coordinator monitors the stream's owner and treats its exit as a cancel, checked before each LLM step and before each tool round. The LLM request in flight is not interrupted.

The run ends on its own at `max_iterations` either way, so this is not a permanent process leak; what the fix prevents is further LLM calls and tool calls after the caller has gone. A caller that needs the in-flight request stopped at a deadline can already use `stream_timeout_ms`.

`test/jido_ai/react/runner_owner_exit_test.exs` fails without the fix ("the runner called the LLM again after its owner exited") and passes with it.

## Rebasing onto a new upstream release

```sh
git remote add upstream https://github.com/agentjido/jido_ai.git   # once
git fetch upstream --tags
git switch fix/react-runner-owner-exit
git rebase <new upstream release tag or commit>
mix deps.get
mix test test/jido_ai/react/runner_owner_exit_test.exs
mix test
```

If upstream has fixed the same behaviour, the test passes without the fix commit, and the fork can drop it and follow upstream.
