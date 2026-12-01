import { expect, type Page, test } from '@playwright/test';

// pietri.dev's ship (marcos, 2026-11-30): a lo-fi cabin with the island in its big window,
// looking round from its middle, the ship turning, and the portal back to the island.

async function inShip(page: Page, path = '/') {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(path);
  const html = page.locator('html');
  await expect(html).toHaveAttribute('data-ship', 'ready', { timeout: 20_000 });
  await expect(html).toHaveAttribute('data-scene', 'ship');
  await expect(html).toHaveAttribute('data-camera-mode', 'ship', { timeout: 20_000 });
  await expect(html).toHaveAttribute('data-camera', 'still', { timeout: 20_000 });
  return errors;
}

test('opens inside the ship looking at the front, with its own buttons', async ({ page }) => {
  const errors = await inShip(page);
  const html = page.locator('html');
  await expect(page).toHaveTitle('pietri.dev');
  await expect(html).toHaveAttribute('data-ship-yaw', '0.00');
  const hud = page.getByRole('navigation', { name: 'Nave' });
  await expect(hud.getByRole('button', { name: /Volver a la isla/ })).toBeVisible();
  await expect(hud.getByRole('button', { name: /Rumbo inicial/ })).toBeVisible();
  await expect(page.locator('.ship-hint')).toHaveCount(1);
  expect(errors).toEqual([]);
});

test('arriving from the island, the ship opens under the portal swirl', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('/?desde=isla');
  await expect(page.locator('.warp')).toHaveAttribute('data-phase', 'in');
  // The swirl clears 0.6 s after the page starts, but on a CI runner the first frame (software
  // WebGL compiling the scene's shaders) can hold the page's thread far longer than that, so
  // the clearing waits for it. Give it the time the other scene tests get.
  await expect(page.locator('.warp')).toHaveAttribute('data-phase', 'idle', { timeout: 60_000 });
});

test('the arrows turn a quarter to the next wall; the heading button comes back', async ({
  page,
}) => {
  test.setTimeout(90_000);
  await inShip(page);
  const html = page.locator('html');
  await page.keyboard.press('ArrowLeft');
  await expect(html).toHaveAttribute('data-ship-yaw', '1.57', { timeout: 20_000 });
  // Shift turns the whole ship instead.
  await page.keyboard.press('Shift+ArrowRight');
  await expect(html).toHaveAttribute('data-ship-turned', 'yes', { timeout: 20_000 });
  await page.getByRole('button', { name: /Rumbo inicial/ }).click();
  await expect(html).toHaveAttribute('data-ship-turned', 'no', { timeout: 20_000 });
  await expect(html).toHaveAttribute('data-ship-yaw', '0.00', { timeout: 20_000 });
});

test('a drag that starts on a window turns the ship, not the head', async ({ page }) => {
  test.setTimeout(90_000);
  await inShip(page);
  const html = page.locator('html');
  const box = (await page.locator('canvas').boundingBox())!;
  // The middle of the screen, a little up, is the big window.
  const x = box.x + box.width / 2;
  const y = box.y + box.height * 0.3;
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x + 120, y, { steps: 6 });
  await page.mouse.up();
  await expect(html).toHaveAttribute('data-ship-turned', 'yes', { timeout: 20_000 });
  await expect(html).toHaveAttribute('data-ship-yaw', '0.00');
});

test('the wheel zooms out of the window', async ({ page }) => {
  test.setTimeout(60_000);
  await inShip(page);
  const html = page.locator('html');
  const before = Number(await html.getAttribute('data-camera-fov'));
  await page.mouse.move(480, 400);
  await page.mouse.wheel(0, -300);
  await expect
    .poll(async () => Number(await html.getAttribute('data-camera-fov')), { timeout: 20_000 })
    .toBeLessThan(before - 5);
});

test('back to the island through the portal button', async ({ page }) => {
  test.setTimeout(60_000);
  // The island lives at unquillo.ar: the test answers for it and sees the page leave.
  await page.route(
    (url) => url.searchParams.get('desde') === 'nave',
    (route) => route.fulfill({ contentType: 'text/html', body: '<title>isla</title>' }),
  );
  const errors = await inShip(page);
  await page.getByRole('button', { name: /Volver a la isla/ }).click();
  await expect(page.locator('html')).toHaveAttribute('data-portal-to', /desde=nave/);
  expect(errors).toEqual([]);
  // The page leaves 0.45 s after the click; a CI runner's busy first frames can delay it.
  await page.waitForURL(/desde=nave/, { timeout: 45_000 });
  await expect(page).toHaveTitle('isla');
});
