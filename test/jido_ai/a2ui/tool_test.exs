defmodule Jido.AI.A2UI.ToolTest do
  use ExUnit.Case, async: true

  alias Jido.AI.A2UI.Tool

  defmodule Checks do
    @behaviour Jido.AI.A2UI.Validator

    @impl true
    def validate([%{"createSurface" => %{"components" => components}}], refs, _context) do
      cond do
        Enum.any?(components, &(&1["component"] == "Marquee")) ->
          {:error, [{"/createSurface/components/1/component", :unknown_component, "'Marquee' is not in the catalog."}]}

        Enum.any?(components, &match?(%{"text" => %{"@path" => "/ref/" <> _}}, &1)) and refs == [] ->
          {:error, ["This binds a reference the card does not declare."]}

        true ->
          :ok
      end
    end
  end

  defmodule Ask do
    use Jido.AI.A2UI.Tool,
      name: "ask_card",
      description: "Ask the person one question on a card.",
      parameters: %{
        "type" => "object",
        "properties" => %{"question" => %{"type" => "string"}, "part" => %{"type" => "string"}},
        "required" => ["question"]
      },
      validator: Jido.AI.A2UI.ToolTest.Checks

    @impl Jido.AI.A2UI.Tool
    def build(params, _context) do
      question = params[:question] || params["question"] || ""
      part = params[:part] || params["part"] || "Text"

      cond do
        String.trim(question) == "" ->
          {:error, ["The question is empty; write one."]}

        question == "leak" ->
          {:error, [%{internal: "state"}]}

        question == "tuple" ->
          {:error, [{"/title", :too_long, "too long"}]}

        true ->
          message = %{
            "version" => "1.0",
            "createSurface" => %{
              "surfaceId" => "talk:1:1",
              "catalogId" => "cards",
              "components" => [
                %{"id" => "root", "component" => "Column", "children" => ["q"]},
                %{"id" => "q", "component" => part, "text" => question}
              ]
            }
          }

          {:ok, [message], ["answer"]}
      end
    end
  end

  defp context(reply \\ :ok) do
    test = self()
    %{a2ui_emit: fn messages, refs -> send(test, {:emitted, messages, refs}) && reply end}
  end

  test "a good call is checked, handed to the host once, and answered shown" do
    assert {:ok, %{"a2ui" => "shown", "surfaces" => ["talk:1:1"], "next" => next}} =
             Ask.run(%{question: "How often?"}, context())

    assert next =~ "end your turn"
    assert_received {:emitted, [%{"createSurface" => %{"surfaceId" => "talk:1:1"}}], ["answer"]}
    refute_received {:emitted, _, _}
  end

  test "the call's own checks refuse as data, and nothing is emitted" do
    assert {:ok, %{"a2ui" => "refused", "errors" => ["The question is empty; write one."]}} =
             Ask.run(%{question: " "}, context())

    refute_received {:emitted, _, _}
  end

  test "the validator's refusal is answered as data, with its path and words" do
    assert {:ok, %{"a2ui" => "refused", "errors" => [words]}} = Ask.run(%{question: "Hi", part: "Marquee"}, context())
    assert words == "/createSurface/components/1/component: 'Marquee' is not in the catalog."
    refute_received {:emitted, _, _}
  end

  test "the host's refusal is answered as data too, and a context without a host refuses" do
    host_refused = context({:error, [{"/surfaceId", :foreign_surface, "Not this conversation's surface."}]})

    assert {:ok, %{"a2ui" => "refused", "errors" => ["/surfaceId: Not this conversation's surface."]}} =
             Ask.run(%{question: "Hi"}, host_refused)

    assert {:ok, %{"a2ui" => "refused", "errors" => [_]}} = Ask.run(%{question: "Hi"}, %{})
  end

  test "an error that is not words never reaches the model: a struct or a map becomes one fixed sentence" do
    map_refused = context({:error, [%{secret: "a person's data", params: %{"pin" => "1234"}}]})

    assert {:ok, %{"a2ui" => "refused", "errors" => ["The card was refused."]}} =
             Ask.run(%{question: "Hi"}, map_refused)

    exception = context({:error, [%RuntimeError{message: "row 42 of users"}]})
    assert {:ok, %{"errors" => ["The card was refused."]}} = Ask.run(%{question: "Hi"}, exception)
  end

  test "build's own refusals go through the same words" do
    assert {:ok, %{"errors" => ["The card was refused."]}} = Ask.run(%{question: "leak"}, context())
    assert {:ok, %{"errors" => ["/title: too long"]}} = Ask.run(%{question: "tuple"}, context())
  end

  test "the fixed call is accepted after a refusal" do
    assert {:ok, %{"a2ui" => "refused"}} = Ask.run(%{question: "Hi", part: "Marquee"}, context())
    assert {:ok, %{"a2ui" => "shown"}} = Ask.run(%{question: "Hi"}, context())
  end

  test "the tool's schema is the parameters the model is given" do
    tool = Jido.Action.Tool.to_tool(Ask)
    assert tool.name == "ask_card"
    assert tool.parameters_schema["required"] == ["question"]
    assert Map.keys(tool.parameters_schema["properties"]) |> Enum.sort() == ["part", "question"]
  end

  test "awaiting_person? holds for a shown card's tool_completed event, and not otherwise" do
    shown = %{kind: :tool_completed, data: %{result: {:ok, %{"a2ui" => "shown", "surfaces" => ["x"]}, []}}}
    refused = %{kind: :tool_completed, data: %{result: {:ok, %{"a2ui" => "refused"}, []}}}
    other = %{kind: :tool_completed, data: %{result: {:ok, %{noted: true}, []}}}
    started = %{kind: :tool_started, data: %{}}

    assert Tool.awaiting_person?(shown)
    refute Tool.awaiting_person?(refused)
    refute Tool.awaiting_person?(other)
    refute Tool.awaiting_person?(started)
  end
end
