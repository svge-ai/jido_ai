defmodule Jido.AI.A2UI.Tool do
  @moduledoc """
  Hands the A2UI messages produced by a tool to a host transport after validation.

  In the A2UI v1.0 prompt, generate, validate loop, a tool can build the messages
  itself or accept generated messages. Pass the resulting list to `emit/4` with a
  `Jido.AI.A2UI.Validator` implementation and an emitter. This module does not choose
  a catalog, a transport, or how the tool reports its result.

      Tool.emit(messages, MyApp.UI.Validator, validation_context, fn validated ->
        MyApp.UI.send_messages(session, validated)
      end)
  """

  @doc """
  Validates a batch, then calls `emit` once with the same messages in the same order.
  The emitter owns framing and delivery. Returns an error from either callback as
  received; the caller decides what to report to the model.
  """
  @spec emit([map()], module(), term(), ([map()] -> :ok | {:error, term()})) :: :ok | {:error, term()}
  def emit(messages, validator, validation_context, emit) when is_list(messages) and is_function(emit, 1) do
    with :ok <- validator.validate(messages, validation_context) do
      emit.(messages)
    end
  end
end
