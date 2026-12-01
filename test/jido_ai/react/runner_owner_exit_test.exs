defmodule Jido.AI.Reasoning.ReAct.RunnerOwnerExitTest do
  @moduledoc """
  The ReAct runner stops when the process consuming its stream exits without halting it,
  for example when `Jido.Exec` kills an action at its timeout. Before the fix the coordinator
  went on: it finished the in-flight LLM call, ran the tools and called the LLM again.
  """
  use ExUnit.Case, async: false
  use Mimic

  alias Jido.AI.Reasoning.ReAct
  alias Jido.AI.Reasoning.ReAct.Config

  defmodule CalculatorTool do
    use Jido.Action,
      name: "calculator",
      description: "simple calculator",
      schema: Zoi.object(%{a: Zoi.integer(), b: Zoi.integer()})

    def run(%{a: a, b: b}, _context) do
      :persistent_term.put({Jido.AI.Reasoning.ReAct.RunnerOwnerExitTest, :tool_runs}, tool_runs() + 1)
      {:ok, %{result: a + b}}
    end

    defp tool_runs, do: :persistent_term.get({Jido.AI.Reasoning.ReAct.RunnerOwnerExitTest, :tool_runs}, 0)
  end

  setup :set_mimic_global

  setup do
    on_exit(fn ->
      :persistent_term.erase({__MODULE__, :llm_calls})
      :persistent_term.erase({__MODULE__, :tool_runs})
    end)

    :ok
  end

  defp count(key), do: :persistent_term.get({__MODULE__, key}, 0)

  test "the coordinator stops when the stream's owner exits mid-run" do
    test_pid = self()

    Mimic.stub(ReqLLM.Generation, :generate_text, fn _model, _messages, _opts ->
      n = count(:llm_calls) + 1
      :persistent_term.put({__MODULE__, :llm_calls}, n)
      send(test_pid, {:llm_call, n})

      case n do
        1 ->
          # The first call is in flight when the owner is killed.
          Process.sleep(150)

          {:ok,
           %{
             message: %{
               content: nil,
               tool_calls: [%{id: "call_1", name: "calculator", arguments: %{"a" => 2, "b" => 3}}]
             },
             finish_reason: :tool_calls,
             usage: %{input_tokens: 4, output_tokens: 2}
           }}

        _ ->
          {:ok,
           %{
             message: %{content: "5", tool_calls: nil},
             finish_reason: :stop,
             usage: %{input_tokens: 6, output_tokens: 1}
           }}
      end
    end)

    config = Config.new(%{model: :capable, tools: [CalculatorTool], streaming: false, max_iterations: 5})

    owner =
      spawn(fn ->
        ReAct.stream("What is 2 + 3?", config, request_id: "req_owner_exit", run_id: "run_owner_exit")
        |> Enum.to_list()
      end)

    assert_receive {:llm_call, 1}, 1_000
    Process.exit(owner, :kill)

    # Long enough for the first call to finish, the tool to run and a second call to start.
    Process.sleep(600)

    assert count(:llm_calls) == 1, "the runner called the LLM again after its owner exited"
    assert count(:tool_runs) == 0, "the runner ran a tool after its owner exited"
  end

  test "a run whose owner stays alive completes as before" do
    Mimic.stub(ReqLLM.Generation, :generate_text, fn _model, _messages, _opts ->
      n = count(:llm_calls) + 1
      :persistent_term.put({__MODULE__, :llm_calls}, n)

      case n do
        1 ->
          {:ok,
           %{
             message: %{
               content: nil,
               tool_calls: [%{id: "call_1", name: "calculator", arguments: %{"a" => 2, "b" => 3}}]
             },
             finish_reason: :tool_calls,
             usage: %{input_tokens: 4, output_tokens: 2}
           }}

        _ ->
          {:ok,
           %{
             message: %{content: "5", tool_calls: nil},
             finish_reason: :stop,
             usage: %{input_tokens: 6, output_tokens: 1}
           }}
      end
    end)

    config = Config.new(%{model: :capable, tools: [CalculatorTool], streaming: false, max_iterations: 5})

    events = ReAct.stream("What is 2 + 3?", config, request_id: "req_owner_alive") |> Enum.to_list()

    assert Enum.any?(events, &(&1.kind == :request_completed))
    assert count(:llm_calls) == 2
    assert count(:tool_runs) == 1
  end
end
