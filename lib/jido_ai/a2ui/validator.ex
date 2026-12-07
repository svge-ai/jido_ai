defmodule Jido.AI.A2UI.Validator do
  @moduledoc """
  What checks a card tool's A2UI messages before they are shown (see `Jido.AI.A2UI.Tool`).

  The host application implements it with its own A2UI validator and catalog, so this library
  depends on neither. `validate/3` gets the messages the tool built, the references it declares
  (a map of name to scope, or a list of names) and the tool's context, and answers `:ok` or the
  errors. An error is a sentence, or `{path, code, words}`; the tool shows the model the words.
  """

  @type error :: String.t() | {String.t(), atom(), String.t()}

  @callback validate(messages :: [map()], refs :: map() | [String.t()], context :: map()) :: :ok | {:error, [error()]}
end
