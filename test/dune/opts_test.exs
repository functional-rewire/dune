defmodule Dune.OptsTest do
  use ExUnit.Case, async: true
  doctest Dune.Opts

  describe "validate!/1" do
    test "defaults parse_timeout to timeout for maps and keyword lists" do
      assert Dune.Opts.validate!(%{}) == Dune.Opts.validate!([])

      for opts <- [%{timeout: 20}, [timeout: 20]] do
        assert %Dune.Opts{timeout: 20, parse_timeout: 20} = Dune.Opts.validate!(opts)
      end
    end

    test "preserves an explicit parse_timeout for maps and keyword lists" do
      for parse_timeout <- [0, 50, :infinity] do
        opts = [timeout: 20, parse_timeout: parse_timeout]
        expected = %Dune.Opts{timeout: 20, parse_timeout: parse_timeout}
        assert Dune.Opts.validate!(opts) == expected
        assert Dune.Opts.validate!(Map.new(opts)) == expected
      end
    end

    test "rejects invalid parse_timeout values for maps and keyword lists" do
      for opts <- [%{parse_timeout: -1}, [parse_timeout: -1]] do
        assert_raise ArgumentError, ~r/parse_timeout/, fn -> Dune.Opts.validate!(opts) end
      end
    end
  end
end
