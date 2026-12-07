defmodule Jido.AI.A2UI.ToolTest do
  use ExUnit.Case, async: true

  alias Jido.AI.A2UI.Tool

  @messages [
    %{"version" => "1.0", "createSurface" => %{"surfaceId" => "s1", "catalogId" => "https://example.org/catalog.json"}},
    %{
      "version" => "1.0",
      "updateComponents" => %{
        "surfaceId" => "s1",
        "components" => [%{"id" => "root", "component" => "Text", "text" => "Hello"}]
      }
    }
  ]

  defmodule Validator do
    @behaviour Jido.AI.A2UI.Validator

    @impl true
    def validate(messages, {test, result}) do
      send(test, {:validate, messages})
      result
    end
  end

  test "passes the batch to the validator before handing it to the emitter in order" do
    assert :ok =
             Tool.emit(@messages, Validator, {self(), :ok}, fn messages ->
               assert_received {:validate, ^messages}
               assert messages == @messages
               send(self(), :emitted)
               :ok
             end)

    assert_received :emitted
    refute_received :emitted
  end

  test "returns a validator's structured error unchanged and does not emit" do
    error = %{
      "error" => %{
        "code" => "VALIDATION_FAILED",
        "surfaceId" => "s1",
        "path" => "/components/0",
        "message" => "Component is not in the catalog."
      }
    }

    assert {:error, ^error} = Tool.emit(@messages, Validator, {self(), {:error, error}}, fn _ -> flunk("emitted") end)
    assert_received {:validate, @messages}
  end

  test "leaves an emitter's error to the caller" do
    assert {:error, :closed} = Tool.emit(@messages, Validator, {self(), :ok}, fn _ -> {:error, :closed} end)
  end
end
