import { cp, readFile, rm, writeFile } from "node:fs/promises";
import { basename, join } from "node:path";
import { readBuiltPage, readBuiltPages, type BuiltAgentPage } from "blume/ai/built-pages.ts";
import { buildLlmsFiles } from "blume/ai/llms.ts";
import { scanProject } from "blume/core/project-graph.ts";

const project = await scanProject(import.meta.dirname, { mode: "build" });
const origin = project.config.deployment.options.site;
const dist = join(import.meta.dirname, "dist");
const site = join(import.meta.dirname, "../site");
const pages = await readBuiltPages(project, dist);
const documents: BuiltAgentPage[] = [];

// Pages serves /name.html at /name but redirects /name/index.html to /name/.
// Preserve the existing canonical URLs and avoid publishing duplicate mirrors.
const directories = new Set(pages.map(page => join(dist, page.route)).filter(dir => dir !== dist));
// Start clean, or a page that no longer exists stays in the published site.
await rm(site, { recursive: true, force: true });
await cp(dist, site, {
  recursive: true,
  filter: path => !directories.has(path) && !path.endsWith(".mdx") && basename(path) !== "vercel.json",
});

for (const page of pages) {
  const name = page.route.slice(1) || "index";
  if (page.route !== "/") {
    await cp(join(dist, name, "index.html"), join(site, name + ".html"));
  }
  if (page.noindex) continue;
  // Blume uses an index for the homepage mirror. Include the actual timer
  // features, pricing and FAQ in the same formats as the other custom pages.
  const document = page.route === "/" ? readBuiltPage(
    await readFile(join(dist, "index.html"), "utf8"), "/", project.config.title,
  ).document : page.document;
  if (!document) throw new Error("No main content for " + page.route);
  document.markdown = document.markdown
    .replaceAll("](/", "](" + origin + "/")
    .replaceAll("](#", "](" + origin + page.route + "#");
  documents.push({ ...page, document });
  await writeFile(join(site, name + ".md"), document.markdown.trim() + "\n");
}

const { index, full } = await buildLlmsFiles(project, { pages: documents });
await writeFile(join(site, "llms.txt"), index.replace(" with its last-modified date", ""));
await writeFile(join(site, "llms-full.txt"), full);
