import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { readBuiltPage, type BuiltAgentPage } from "blume/ai/built-pages.ts";
import { buildLlmsFiles } from "blume/ai/llms.ts";
import { scanProject } from "blume/core/project-graph.ts";

// Cloudflare publishes site/ as-is. Feed the HTML directly to Blume so the
// website, appcast and checkout redirects don't require a build on deploy.
const project = await scanProject(import.meta.dirname, { mode: "build" });
const site = join(import.meta.dirname, "../../site");
const pages: BuiltAgentPage[] = [];
for (const file of (await readdir(site)).sort()) {
  if (!file.endsWith(".html") || file === "404.html") continue;
  const name = file.slice(0, -5);
  const route = name === "index" ? "/" : "/" + name;
  const html = await readFile(join(site, file), "utf8");
  const page = readBuiltPage(html, route, project.config.title);
  if (page.noindex) continue;
  if (!page.document) throw new Error(`Missing Blume content in ${file}`);
  const { document } = page;
  document.markdown = document.markdown
    .replaceAll("](/", "](https://sleepbar.app/")
    .replaceAll("](#", `](https://sleepbar.app${route}#`);
  pages.push({ ...page, document });
  await writeFile(join(site, name + ".md"), document.markdown.trim() + "\n");
}

const { index, full } = await buildLlmsFiles(project, { pages });
await writeFile(join(site, "llms.txt"), index.replace(" with its last-modified date", "").trimEnd() + "\n");
await writeFile(join(site, "llms-full.txt"), full.trimEnd() + "\n");
