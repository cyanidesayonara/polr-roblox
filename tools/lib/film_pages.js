// Turns every page in a folder into a PNG beside it, for tools/film.luau:
// one browser, four tabs. Usage: node tools/lib/film_pages.js <folder>
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const TABS = 4;

(async () => {
  const dir = path.resolve(process.argv[2]);
  const pages = fs.readdirSync(dir).filter((f) => f.endsWith(".html"));
  const browser = await chromium.launch();
  const tab = async () => {
    const page = await browser.newPage();
    for (let file = pages.pop(); file; file = pages.pop()) {
      await page.goto("file://" + path.join(dir, file));
      const [w, h] = await page.evaluate(() => {
        const box = document.querySelector("img").getBoundingClientRect();
        return [Math.round(box.width), Math.round(box.height)];
      });
      await page.setViewportSize({ width: w, height: h });
      await page.screenshot({ path: path.join(dir, file.replace(".html", ".png")) });
    }
  };
  await Promise.all(Array.from({ length: TABS }, tab));
  await browser.close();
})().catch((error) => {
  console.error(error);
  process.exit(1);
});
