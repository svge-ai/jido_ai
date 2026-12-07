defmodule Jido.AI.A2UI.SignalsTest do
  use ExUnit.Case, async: true

  alias Jido.AI.A2UI.Signals

  test "an action becomes an ai.a2ui.action signal" do
    assert {:ok, signal} =
             Signals.action(%{
               surface_id: "talk:1:3",
               name: "answer",
               context: %{"card" => "3", "pick" => ["c2"]},
               action_id: "a1",
               question: "How often?",
               answer: "Three times a week"
             })

    assert signal.type == "ai.a2ui.action"
    assert signal.data.surface_id == "talk:1:3"
    assert signal.data.context == %{"card" => "3", "pick" => ["c2"]}
  end

  test "the answer is the next user turn, in words" do
    {:ok, signal} =
      Signals.action(%{surface_id: "s", name: "answer", question: "How often?", answer: "Three times a week"})

    assert Signals.user_turn(signal) == "Answered 'How often?': Three times a week"
    assert Signals.user_turn(%{name: "skip", question: "How often?"}) == "Tapped skip on 'How often?'"
    assert Signals.user_turn(%{"answer" => "Daily"}) == "Answered: Daily"
  end

  test "append adds exactly one user turn" do
    messages = [%{role: :system, content: "x"}, %{role: :assistant, content: "y"}]
    {:ok, signal} = Signals.action(%{surface_id: "s", name: "answer", question: "Q?", answer: "A"})
    assert Signals.append(messages, signal) == messages ++ [%{role: :user, content: "Answered 'Q?': A"}]
  end
end
