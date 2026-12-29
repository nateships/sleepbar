import { defineConfig } from "blume";

export default defineConfig({
  title: "SleepBar",
  description: "SleepBar is a menu bar sleep timer for macOS 14 Sonoma or later.",
  deployment: { site: "https://sleepbar.nateships.dev" },
  content: { sources: [] },
  seo: { og: { enabled: false } },
  search: false,
  agents: {
    // Keep the existing crawler policy without adding a content-use declaration.
    contentSignals: false,
    llmsTxt: {
      details: "Install with `brew install --cask nateships/tap/sleepbar` or [download the signed DMG](https://github.com/nateships/sleepbar/releases/latest/download/SleepBar.dmg). The 7-day trial requires no card. A [one-time $4.20 license](https://sleepbar.nateships.dev/purchase) covers up to 3 Macs and includes lifetime updates. See the [release notes](https://github.com/nateships/sleepbar/releases) for changes.",
    },
    agentReadability: false,
    api: false,
    catalog: false,
    skillMd: false,
  },
});
