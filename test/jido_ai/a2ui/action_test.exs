defmodule Jido.AI.A2UI.ActionTest do
  use ExUnit.Case, async: true

  alias Jido.AI.Signal.A2UIAction

  @payload %{
    "name" => "submitForm",
    "surfaceId" => "contact_form_1",
    "sourceComponentId" => "submit_button",
    "timestamp" => "2026-06-02T08:57:23Z",
    "context" => %{"isSubscribed" => true}
  }
  @message %{"version" => "1.0", "action" => @payload}

  test "the v1.0 action example becomes a typed signal with its event timestamp" do
    assert {:ok, signal} = A2UIAction.from_message(@message)
    assert signal.type == "ai.a2ui.action"
    assert signal.source == "/ai/a2ui"

    assert signal.data == %{
             name: "submitForm",
             surface_id: "contact_form_1",
             source_component_id: "submit_button",
             timestamp: "2026-06-02T08:57:23Z",
             context: %{"isSubscribed" => true}
           }
  end

  test "preserves optional userMessage and metadata and keeps an empty context" do
    metadata = %{"extensions" => %{"https://example.org/extensions/context/v1" => %{"trace" => "a1"}}}
    action = Map.merge(@payload, %{"userMessage" => "Submitted contact form", "metadata" => metadata, "context" => %{}})
    assert {:ok, %{data: data}} = A2UIAction.from_message(%{@message | "action" => action})
    assert %{user_message: "Submitted contact form", metadata: ^metadata, context: %{}} = data
    assert data.context == %{}
  end

  test "requires every mandatory field, including context, and checks signal field types" do
    for key <- Map.keys(@payload) do
      assert {:error, _} = A2UIAction.from_message(%{@message | "action" => Map.delete(@payload, key)})
    end

    assert {:error, _} = A2UIAction.from_message(put_in(@message, ["action", "context"], []))
  end

  test "refuses other protocol versions and envelopes with more than one message" do
    assert {:error, :invalid_a2ui_action_envelope} = A2UIAction.from_message(%{@message | "version" => "0.9"})
    assert {:error, :invalid_a2ui_action_envelope} = A2UIAction.from_message(Map.put(@message, "error", %{}))
  end

  test "native signal data does not accept host conversation or idempotency fields" do
    data = %{name: "submit", surface_id: "s", source_component_id: "b", timestamp: @payload["timestamp"], context: %{}}
    assert {:ok, %{data: ^data}} = A2UIAction.new(data)

    for field <- [:action_id, :question, :answer] do
      assert {:error, _} = A2UIAction.new(Map.put(data, field, "host data"))
    end
  end
end
