defmodule Jido.AI.A2UI.LiveCardsTest do
  use ExUnit.Case, async: true

  alias Jido.AI.A2UI.LiveCards

  @messages [%{role: :system, content: "You set up goals."}, %{role: :user, content: "Hello"}]

  test "with cards in the context, a note goes after the system messages, one line a card" do
    cards = [
      %{id: "talk:1:1", status: :answered, summary: "How often?", answer: "Daily"},
      %{id: "talk:1:2", status: :open, summary: "What time?"}
    ]

    assert {:ok, %{messages: [system, note, user]}} =
             LiveCards.transform_request(%{messages: @messages}, nil, nil, %{a2ui_cards: cards})

    assert system == hd(@messages)
    assert user == List.last(@messages)
    assert note.role == :system

    assert note.content ==
             "Cards in this conversation (do not ask again what one asks):\n" <>
               "- talk:1:1 (answered): How often?. Answered: Daily\n- talk:1:2 (open): What time?"
  end

  test "no cards, no change" do
    assert {:ok, %{}} = LiveCards.transform_request(%{messages: @messages}, nil, nil, %{})
    assert {:ok, %{}} = LiveCards.transform_request(%{messages: @messages}, nil, nil, %{a2ui_cards: []})
  end

  test "it is a valid request transformer" do
    assert {:ok, LiveCards} = Jido.AI.Reasoning.ReAct.RequestTransformer.validate(LiveCards)
  end
end
