# Compare the default allowlist across Elixir or OTP versions.
# Run these commands on each toolchain, changing before.txt to after.txt on the second run.
#
#   mix compile --force
#   mix run --no-compile scripts/allowlist.exs > before.txt
#
# Then run `diff -u before.txt after.txt` to review changes, including new arities.

for {module, functions} <- Dune.Allowlist.Default.spec().modules,
    {name, arity, status} <- functions do
  mfa = Exception.format_mfa(module, name, arity)

  case status do
    {:shimmed, shim_module, shim_name} ->
      # Shims receive the evaluation environment as an extra argument.
      "#{mfa} shimmed -> #{Exception.format_mfa(shim_module, shim_name, arity + 1)}"

    status ->
      "#{mfa} #{status}"
  end
end
|> Enum.sort()
|> Enum.each(&IO.puts/1)
