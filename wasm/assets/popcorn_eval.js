// Entry point loaded on demand by the PopcornEval hook in the main app.
// Boots one Popcorn VM per page and exposes a small eval API.
import { Popcorn } from "@swmansion/popcorn";

let vm = null;

export function boot() {
  vm ??= Popcorn.init({
    onStdout: () => {},
    onStderr: (text) => console.warn("[popcorn]", text),
  }).catch((error) => {
    vm = null;
    throw error;
  });
  return vm;
}

// opts: {inspect: {pretty, limit, ...}, bindings}. See ElixirKatas.EvalCore.
// Resolves to {ok, value, error, parts, bindings, output}.
export async function evalElixir(code, opts = {}) {
  const popcorn = await boot();
  return popcorn.call("kata_eval", ["eval", code, opts], { timeoutMs: 10_000 });
}
