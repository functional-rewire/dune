defmodule Example.SessionLimits do
  @moduledoc """
  Application-side limits for one short playground session.

  Keep the state inside the worker. Only the reply is intended for display.
  See examples/README.md for what these limits cover.
  """

  @max_input_bytes 1024
  @max_display_bytes 256
  @attempts 10
  @opts [allowlist: Dune.Allowlist.Default, parse_timeout: 150, timeout: 150]

  def new, do: {Dune.Session.new(), @attempts}

  def step(:expired, _source), do: {{:error, :expired}, :expired}

  def step({session, remaining}, source) do
    {reply, next} =
      if is_binary(source) and byte_size(source) <= @max_input_bytes and String.valid?(source) do
        evaluate(session, source)
      else
        {{:error, :invalid_input}, session}
      end

    # Count every attempt and release the session after the last one.
    state = if remaining == 1, do: :expired, else: {next, remaining - 1}
    {reply, state}
  end

  defp evaluate(session, source) do
    candidate = Dune.Session.eval_string(session, source, @opts)

    case candidate.last_result do
      %Dune.Success{inspected: text, stdio: output} ->
        if byte_size(text) + byte_size(output) <= @max_display_bytes and
             String.valid?(text) and String.valid?(output) do
          {{:ok, text, output}, candidate}
        else
          {{:error, :invalid_output}, session}
        end

      %Dune.Failure{type: type} ->
        {{:error, type}, session}
    end
  end
end
