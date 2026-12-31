import { defineConfig } from "@playwright/test"

export default defineConfig({
  testMatch: "tests/*.pw.ts",
  outputDir: "node_modules/.cache/milo-playwright",
  use: {
    offline: true,
    launchOptions: { executablePath: process.env.MILO_BROWSER },
  },
})
