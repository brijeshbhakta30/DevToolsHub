// Builds the extension into dist/, which Chrome can load as it is.
import { cp, readFile, rm, writeFile } from "node:fs/promises";
import { build, context } from "esbuild";

const options = {
  entryPoints: { app: "src/ui/app.ts", background: "src/background.ts", worker: "src/worker.ts", "tool-worker": "src/tool-worker.ts" },
  outdir: "dist",
  bundle: true,
  format: "esm",
  target: "chrome125",
};

await rm("dist", { recursive: true, force: true });
await cp("static", "dist", { recursive: true });
// A release takes its version from its tag. Other builds use the one in package.json.
const version = process.env.EXTENSION_VERSION || JSON.parse(await readFile("package.json", "utf8")).version;
const manifest = JSON.parse(await readFile("static/manifest.json", "utf8"));
await writeFile("dist/manifest.json", JSON.stringify({ ...manifest, version }, null, 2));

if (process.argv.includes("--watch")) await (await context(options)).watch();
else await build(options);
