defmodule Jido.AI.Signal.A2UIAction do
  @moduledoc """
  The renderer's [A2UI v1.0 action](https://github.com/google/A2UI/blob/53a931343970b374ee4a213ef036282afd5f27b4/specification/v1_0/docs/a2ui_protocol.md#action)
  as an `ai.a2ui.action` signal. Signal data uses Elixir field names; nested JSON
  objects stay as received. The renderer timestamp belongs to the payload and
  is separate from the CloudEvent's time.
  """

  use Jido.AI.Signal.Definition,
    type: "ai.a2ui.action",
    default_source: "/ai/a2ui",
    schema: [
      name: [type: :string, required: true, doc: "The action's name"],
      surface_id: [type: :string, required: true, doc: "The originating surface"],
      source_component_id: [type: :string, required: true, doc: "The component that triggered the action"],
      timestamp: [type: :string, required: true, doc: "The renderer's ISO 8601 event timestamp"],
      context: [type: :map, required: true, doc: "Resolved action context"],
      user_message: [type: :string, doc: "The renderer's optional description of the action"],
      metadata: [type: :map, doc: "Optional renderer metadata, including extensions"]
    ]

  @wire_fields [
    {"name", :name},
    {"surfaceId", :surface_id},
    {"sourceComponentId", :source_component_id},
    {"timestamp", :timestamp},
    {"context", :context},
    {"userMessage", :user_message},
    {"metadata", :metadata}
  ]

  @doc """
  Builds a signal from a decoded, schema-validated A2UI v1.0 action envelope.
  Checks the envelope version and required signal field types; callers validate
  the wire schema (including the timestamp format) before adapting it here.
  """
  @spec from_message(map()) :: {:ok, Jido.Signal.t()} | {:error, term()}
  def from_message(%{"version" => "1.0", "action" => action} = message)
      when map_size(message) == 2 and is_map(action) do
    data = for {key, field} <- @wire_fields, {:ok, value} <- [Map.fetch(action, key)], into: %{}, do: {field, value}
    new(data)
  end

  def from_message(_message), do: {:error, :invalid_a2ui_action_envelope}
end
