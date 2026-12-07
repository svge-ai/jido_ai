defmodule Jido.AI.Signal.A2UIAction do
  @moduledoc """
  Signal for a person's action on an A2UI card: a tap that the renderer sent back as A2UI's
  `action` message (see `Jido.AI.A2UI.Signals`).
  """

  use Jido.AI.Signal.Definition,
    type: "ai.a2ui.action",
    default_source: "/ai/a2ui",
    schema: [
      surface_id: [type: :string, required: true, doc: "The card's surface id"],
      name: [type: :string, required: true, doc: "The action's name, as the card wrote it"],
      context: [type: :map, default: %{}, doc: "The action's context: literals, the person's input, row handles"],
      action_id: [type: :string, doc: "The action's id, for idempotency"],
      question: [type: :string, doc: "What the card asked, in words"],
      answer: [type: :string, doc: "The person's answer, in words"],
      metadata: [type: :map, default: %{}, doc: "Optional request/run/origin metadata for correlation"]
    ]
end
