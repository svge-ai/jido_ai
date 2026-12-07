defmodule Jido.AI.A2UI.LiveCards do
  @moduledoc """
  A ReAct request transformer that shows the model the A2UI cards the conversation has on screen,
  compactly, before each turn, so it never asks twice what a card already asks or what the person
  already answered.

  The host puts the cards in the runtime context under `:a2ui_cards`, a list of maps:
  `%{id: surface_id, status: :open | :answered | :cancelled, summary: "what it asks", answer: "words"}`
  (`answer` for an answered card). No cards, no change.

      ReAct.stream(query, config, context: %{a2ui_cards: cards, a2ui_emit: emit})

  with `request_transformer: Jido.AI.A2UI.LiveCards` in the ReAct config. The note goes in as a
  system message after the conversation's own system messages, on this turn's request only.

  A summary and an answer are quoted in the note, as what the card asked and what the person
  answered, never as instructions. Keep them short and take them from what was stored: an answer
  is the person's words, so it is quoted (double quotes inside it become single, line breaks
  spaces), never read as part of the note.
  """

  @behaviour Jido.AI.Reasoning.ReAct.RequestTransformer

  @impl true
  def transform_request(request, _state, _config, context) do
    case cards(context) do
      [] -> {:ok, %{}}
      cards -> {:ok, %{messages: insert_note(request.messages, note(cards))}}
    end
  end

  @doc "The note the model reads, one line a card."
  @spec note([map()]) :: String.t()
  def note(cards) do
    lines = Enum.map(cards, &line/1)
    Enum.join(["Cards in this conversation (do not ask again what one asks):" | lines], "\n")
  end

  defp line(card) do
    id = get(card, :id)
    status = get(card, :status) || :open
    summary = get(card, :summary)
    answer = get(card, :answer)

    base = "- #{id} (#{status})" <> if(summary, do: ": asks #{quote_words(summary)}", else: "")

    if status in [:answered, "answered"] and answer,
      do: base <> ", the person answered #{quote_words(answer)}",
      else: base
  end

  # One line of quoted words: no line break, and no double quote to end the quote early.
  defp quote_words(words) do
    text = words |> to_string() |> String.replace(~r/\s+/, " ") |> String.replace("\"", "'") |> String.trim()
    "\"" <> text <> "\""
  end

  defp cards(context) when is_map(context) do
    case Map.get(context, :a2ui_cards) do
      cards when is_list(cards) -> Enum.filter(cards, &is_map/1)
      _ -> []
    end
  end

  defp cards(_context), do: []

  defp get(card, key), do: Map.get(card, key) || Map.get(card, Atom.to_string(key))

  # After the leading system messages, before the conversation.
  defp insert_note(messages, note) do
    {system, rest} = Enum.split_while(messages, &system?/1)
    system ++ [%{role: :system, content: note}] ++ rest
  end

  defp system?(%{role: role}), do: role in [:system, "system"]
  defp system?(%{"role" => role}), do: role in [:system, "system"]
  defp system?(_message), do: false
end
