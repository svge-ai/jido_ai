defmodule Jido.AI.A2UI.Validator do
  @moduledoc """
  The validation callback used by `Jido.AI.A2UI.Tool` before emitting agent-to-renderer
  messages. The host supplies the validator and its context, such as the renderer's
  advertised catalogs or its current surface state. The error term belongs to the validator.
  """

  @callback validate(messages :: [map()], context :: term()) :: :ok | {:error, term()}
end
