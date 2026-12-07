defmodule Jido.AI.A2UI.Signals do
  @moduledoc """
  A person's action on an A2UI card, back into the conversation.

  A card tool ends the model's turn (`Jido.AI.A2UI.Tool`); the person's tap starts the next one.
  `action/1` makes the `ai.a2ui.action` signal (`Jido.AI.Signal.A2UIAction`) from the tap, the
  card's question and the answer in words. `user_turn/1` is that answer as the next user
  message, in words the model reads ("Answered 'How often?': Three times a week"), and `append/2`
  adds it to a list of chat messages.

  The answer's words are the host's to make from the records it stored, never the raw context:
  what the conversation is told is what was kept.
  """

  alias Jido.AI.Signal.A2UIAction

  @doc "The `ai.a2ui.action` signal for a tap: `surface_id`, `name`, `context`, `action_id`, `question`, `answer`."
  @spec action(map()) :: {:ok, Jido.Signal.t()} | {:error, term()}
  def action(attrs) when is_map(attrs), do: A2UIAction.new(attrs)

  @doc "The answer as the next user turn's words."
  @spec user_turn(Jido.Signal.t() | map()) :: String.t()
  def user_turn(%{data: data}) when is_map(data), do: user_turn(data)

  def user_turn(data) when is_map(data) do
    question = field(data, :question)
    answer = field(data, :answer)
    name = field(data, :name)

    cond do
      present?(question) and present?(answer) -> "Answered '#{question}': #{answer}"
      present?(question) -> "#{label(name)} on '#{question}'"
      present?(answer) -> "Answered: #{answer}"
      true -> "#{label(name)} on the card"
    end
  end

  @doc "Appends the answer to chat messages as the next user turn."
  @spec append([map()], Jido.Signal.t() | map()) :: [map()]
  def append(messages, action) when is_list(messages), do: messages ++ [%{role: :user, content: user_turn(action)}]

  defp field(data, key), do: Map.get(data, key) || Map.get(data, Atom.to_string(key))

  defp present?(value), do: is_binary(value) and String.trim(value) != ""

  defp label(name) when is_binary(name) and name != "", do: "Tapped " <> name
  defp label(_name), do: "Tapped"
end
