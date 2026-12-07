// Builds the browser runtime into the main app's static assets.
// The popcorn plugin runs `mix popcorn.cook` and copies the worker,
// Wasm VM and packaged apps (otp/) next to popcorn_eval.js.
import * as esbuild from "esbuild";
import { popcorn } from "@swmansion/popcorn/esbuild";
import { rm } from "node:fs/promises";

const outdir = "../../priv/static/assets/popcorn";
await rm(outdir, { recursive: true, force: true });

await esbuild.build({
  entryPoints: ["popcorn_eval.js"],
  bundle: true,
  format: "esm",
  minify: true,
  outdir,
  plugins: [popcorn({ rootDir: ".." })],
});
