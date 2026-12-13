Code.require_file("../examples/session_limits.exs", __DIR__)

defmodule SessionLimitsExampleTest do
  use ExUnit.Case, async: true

  alias Example.SessionLimits, as: Limits

  test "checks input bytes and UTF-8 before evaluation" do
    input = String.duplicate(" ", 1023) <> "1"
    assert {{:ok, "1", ""}, state} = Limits.step(Limits.new(), input)
    assert {{:error, :invalid_input}, state} = Limits.step(state, input <> " ")
    assert {{:error, :invalid_input}, _} = Limits.step(state, <<255>>)
  end

  test "counts standard output and inspected text together, in bytes" do
    # 252 bytes of text, a newline and the three bytes of :ok.
    text = String.duplicate("é", 126)
    output = text <> "\n"
    assert {{:ok, ":ok", ^output}, state} = Limits.step(Limits.new(), ~s|IO.puts("#{text}")|)
    assert {{:error, :invalid_output}, _} = Limits.step(state, ~s|IO.puts("#{text}x")|)
  end

  test "keeps the last accepted bindings after an oversized reply or a failed step" do
    assert {{:ok, "2", ""}, state} = Limits.step(Limits.new(), "x = 2")
    oversized = String.duplicate("a", 255)
    assert {{:error, :invalid_output}, state} = Limits.step(state, ~s|x = "#{oversized}"|)
    assert {{:error, :exception}, state} = Limits.step(state, "x = 1 / 0")
    assert {{:ok, "3", ""}, _} = Limits.step(state, "x + 1")
  end

  test "charges failed and rejected attempts and discards exhausted state" do
    {{:error, :exception}, state} = Limits.step(Limits.new(), "1 / 0")

    state =
      Enum.reduce(1..8, state, fn _, state ->
        {{:error, :invalid_input}, next} = Limits.step(state, <<255>>)
        next
      end)

    assert {{:ok, "1", ""}, :expired} = Limits.step(state, "1")
    assert {{:error, :expired}, :expired} = Limits.step(:expired, "2")
  end
end
