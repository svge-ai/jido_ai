defmodule Jido.AI.A2UI.Tool do
  @moduledoc """
  A card tool: a `Jido.Action` that shows the person an [A2UI](https://a2ui.org) card and ends the
  model's turn.

  The model calls the tool with content only (the words of a question, its choices); the tool
  builds the card's A2UI messages itself from a fixed layout (`build/2`), so the model fills the
  content and never the layout. Then, in order:

  1. the validator (`Jido.AI.A2UI.Validator`) checks the messages;
  2. `context[:a2ui_emit]`, a function the host puts in the tool's context, hands them to whatever
     shows them (`emit.(messages, refs)`, answering `:ok` or `{:error, errors}`);
  3. the tool answers `%{"a2ui" => "shown", "surfaces" => ids}`.

  A refusal at any step (the call's own checks in `build/2`, the validator, or the host) is not
  an error: the tool answers it as data, `%{"a2ui" => "refused", "errors" => [words]}`, so the
  model reads what was wrong and fixes its call in its next turn. Only words reach the model: an
  error is a sentence, or `{path, code, words}`; anything else (a changeset, an exception, a
  state) is answered as "The card was refused.", and the host logs its own term.

  A card ends the turn: the person's answer starts the next one (`Jido.AI.A2UI.Signals`). A
  stream consumer stops when `awaiting_person?/1` holds for an event, so no model call waits
  through a person's thinking time.

      defmodule MyApp.AskCard do
        use Jido.AI.A2UI.Tool,
          name: "ask_card",
          description: "Ask the person one question on a card.",
          parameters: %{"type" => "object", "properties" => %{"question" => %{"type" => "string"}}, "required" => ["question"]},
          validator: MyApp.CardValidator

        @impl Jido.AI.A2UI.Tool
        def build(%{question: question}, context), do: {:ok, [create_surface(question, context)], ["answer"]}
      end

  `parameters` is the JSON Schema the model is given. jido_action does not validate a JSON Schema
  map against a call, so `build/2` checks what it relies on and answers `{:error, words}`.
  """

  @doc """
  Builds the card's A2UI messages from the call's parameters: `{:ok, messages, refs}`, the
  references the card binds (a map of name to scope, or names); or `{:error, words}`.
  """
  @callback build(params :: map(), context :: map()) :: {:ok, [map()], map() | [String.t()]} | {:error, [String.t()]}

  @shown "Shown. The person answers on the card; end your turn now."
  @refused "Not shown. Fix the call and call the tool again."

  defmacro __using__(opts) do
    name = Keyword.fetch!(opts, :name)
    description = Keyword.fetch!(opts, :description)
    parameters = Keyword.fetch!(opts, :parameters)
    validator = Keyword.fetch!(opts, :validator)

    quote do
      @behaviour Jido.AI.A2UI.Tool

      use Jido.Action,
        name: unquote(name),
        description: unquote(description),
        schema: unquote(parameters)

      @a2ui_validator unquote(validator)

      @impl Jido.Action
      def run(params, context), do: Jido.AI.A2UI.Tool.run(__MODULE__, @a2ui_validator, params, context)
    end
  end

  @doc false
  def run(module, validator, params, context) do
    context = context || %{}

    with {:ok, messages, refs} <- built(module, params, context),
         :ok <- checked(validator, messages, refs, context),
         :ok <- emitted(messages, refs, context) do
      {:ok, %{"a2ui" => "shown", "surfaces" => surface_ids(messages), "next" => @shown}}
    else
      {:refused, words} -> {:ok, %{"a2ui" => "refused", "errors" => words, "next" => @refused}}
    end
  end

  defp built(module, params, context) do
    case module.build(params, context) do
      {:ok, messages, refs} when is_list(messages) -> {:ok, messages, refs}
      {:error, words} -> {:refused, Enum.map(List.wrap(words), &words/1)}
    end
  end

  defp checked(validator, messages, refs, context) do
    case validator.validate(messages, refs, context) do
      :ok -> :ok
      {:error, errors} -> {:refused, Enum.map(errors, &words/1)}
    end
  end

  defp emitted(messages, refs, context) do
    case Map.get(context, :a2ui_emit) do
      emit when is_function(emit, 2) ->
        case emit.(messages, refs) do
          :ok -> :ok
          {:error, errors} -> {:refused, Enum.map(List.wrap(errors), &words/1)}
        end

      _ ->
        {:refused, ["There is nowhere to show a card in this conversation."]}
    end
  end

  # Only words meant for the model reach it. Anything else (a changeset, an exception, a state
  # map) may hold what the model must never see, so it becomes one fixed sentence; the host logs
  # its own term.
  @unrecognized "The card was refused."

  defp words({path, _code, words}) when is_binary(words) and is_binary(path) and path != "", do: "#{path}: #{words}"
  defp words({_path, _code, words}) when is_binary(words), do: words
  defp words(words) when is_binary(words), do: words
  defp words(_other), do: @unrecognized

  defp surface_ids(messages) do
    for message <- messages, {_kind, %{"surfaceId" => id}} <- Map.drop(message, ["version"]), uniq: true, do: id
  end

  @doc """
  Whether a ReAct runtime event shows a card tool's card was shown: the turn ends there, and
  the person's answer starts the next one.
  """
  @spec awaiting_person?(term()) :: boolean()
  def awaiting_person?(%{kind: :tool_completed, data: %{result: result}}), do: shown?(result)
  def awaiting_person?(_event), do: false

  defp shown?({:ok, %{"a2ui" => "shown"}, _effects}), do: true
  defp shown?({:ok, %{"a2ui" => "shown"}}), do: true
  defp shown?({:ok, %{a2ui: "shown"}, _effects}), do: true
  defp shown?({:ok, %{a2ui: "shown"}}), do: true
  defp shown?(_result), do: false
end
