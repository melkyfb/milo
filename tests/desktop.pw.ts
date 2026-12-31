import { expect, test } from "@playwright/test"
import { join } from "node:path"

test.use({ locale: "pt-BR" })

test("English default shell retries offline via keyboard and button", async ({ page }) => {
  const unexpected: string[] = []
  await page.route("**/*", route => {
    const url = new URL(route.request().url())
    if (url.origin !== "https://milo.invalid" ||
        !/^\/(assets\/[\w.-]+)?$/.test(url.pathname)) {
      unexpected.push(url.href)
      return route.abort()
    }
    return route.fulfill({
      path: join("apps/desktop/dist", url.pathname === "/" ? "index.html" : url.pathname),
    })
  })
  await page.addInitScript(() => {
    let calls = 0
    Object.assign(window, {
      __TAURI_INTERNALS__: {
        async invoke(cmd: string) {
          if (cmd !== "probe" || ++calls === 1) throw Error("synthetic failure")
          return {
            fts: true, protectedReopen: true, offline: true, vectors: true,
            coldMs: calls, warmMs: 1, sensitiveStorageAllowed: false,
          }
        },
      },
    })
  })
  await page.goto("https://milo.invalid/")
  await expect(page.locator("html")).toHaveAttribute("lang", "en")
  const status = page.getByRole("status")
  await expect(status).toContainText("Could not complete the local test.")
  await page.keyboard.press("Control+Enter")
  await expect(status).toContainText("Created in 2 ms")
  await page.getByRole("button", { name: "Run test again" }).click()
  await expect(status).toContainText("Created in 3 ms")
  await expect(page.getByText(/Sensitive data is blocked/)).toBeVisible()
  expect(unexpected).toEqual([])
})
