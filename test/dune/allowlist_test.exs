defmodule Dune.AllowlistTest do
  use ExUnit.Case, async: true

  doctest Dune.Allowlist

  describe "restrict/2" do
    defmodule NarrowerAllowlist do
      use Dune.Allowlist, extend: Dune.Allowlist.Default

      restrict Process, :all
      restrict Enum, only: [:shuffle]
      restrict Enum, only: [:join]
    end

    test "only the selected inherited entries change, across all arities" do
      for {module, functions} <- Dune.Allowlist.Default.spec().modules,
          {name, arity, _status} <- functions do
        expected =
          if module == Process or (module == Enum and name in [:shuffle, :join]) do
            :restricted
          else
            Dune.Allowlist.Default.fun_status(module, name, arity)
          end

        assert NarrowerAllowlist.fun_status(module, name, arity) == expected,
               "unexpected status for #{Exception.format_mfa(module, name, arity)}"
      end
    end

    test "applies restrictions to string, quoted and session evaluations" do
      opts = [allowlist: NarrowerAllowlist]
      assert %Dune.Failure{type: :restricted} = Dune.eval_string("Enum.shuffle([1])", opts)

      assert %Dune.Failure{type: :restricted} =
               Dune.eval_quoted(quote(do: Process.sleep(0)), opts)

      session =
        Dune.Session.new()
        |> Dune.Session.eval_string("xs = [1, 2]", opts)
        |> Dune.Session.eval_string("Enum.join(xs)", opts)

      assert %Dune.Failure{type: :restricted} = session.last_result

      assert %Dune.Success{value: 3} =
               Dune.Session.eval_string(session, "Enum.sum(xs)", opts).last_result
    end

    test "rejects modules absent from the parent" do
      assert_raise ArgumentError, ~r/not in the inherited allowlist/, fn ->
        defmodule MissingModule do
          use Dune.Allowlist, extend: Dune.Allowlist.Default
          restrict File, :all
        end
      end
    end

    test "rejects unknown function names" do
      assert_raise ArgumentError, "unknown inherited function :shufle", fn ->
        defmodule MissingFunction do
          use Dune.Allowlist, extend: Dune.Allowlist.Default
          restrict Enum, only: [:shufle]
        end
      end
    end
  end

  describe "use/2" do
    test "creates a new sandbox " do
      defmodule CustomAllowlist do
        use Dune.Allowlist

        allow Kernel, only: [:+, :*, :-, :/, :div, :rem]
        allow Integer, only: [:pow]
      end

      assert :allowed = CustomAllowlist.fun_status(Kernel, :+, 2)
      assert :restricted = CustomAllowlist.fun_status(Kernel, :<>, 2)
      assert :undefined_function = CustomAllowlist.fun_status(Kernel, :foo, 1)

      assert :allowed = CustomAllowlist.fun_status(Integer, :pow, 2)
      assert :restricted = CustomAllowlist.fun_status(Integer, :to_string, 1)
      assert :undefined_function = CustomAllowlist.fun_status(Integer, :foo, 1)

      assert :restricted = CustomAllowlist.fun_status(String, :upcase, 1)

      assert :undefined_module = CustomAllowlist.fun_status(Foo, :foo, 1)
    end

    test "extends an existing sandbox " do
      defmodule CustomModule do
        def authorized(i), do: i + 1
        def forbidden(i), do: i - 1
      end

      defmodule ExtendedAllowlist do
        use Dune.Allowlist, extend: Dune.Allowlist.Default

        allow CustomModule, only: [:authorized]
      end

      assert :allowed = ExtendedAllowlist.fun_status(String, :upcase, 1)
      assert :restricted = ExtendedAllowlist.fun_status(String, :to_atom, 1)

      assert :allowed = ExtendedAllowlist.fun_status(CustomModule, :authorized, 1)
      assert :restricted = ExtendedAllowlist.fun_status(CustomModule, :forbidden, 1)

      assert :undefined_module = ExtendedAllowlist.fun_status(Foo, :foo, 1)
    end
  end
end
