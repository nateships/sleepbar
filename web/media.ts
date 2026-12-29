import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

// Keep the public file paths stable for existing links. Give new shares and
// embeds a fresh cache key whenever the underlying image changes.
export function mediaUrl(file: string) {
  const path = "/media/" + file;
  const version = createHash("sha256").update(readFileSync("public" + path)).digest("hex").slice(0, 10);
  return path + "?v=" + version;
}
