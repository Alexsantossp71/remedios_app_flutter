import { test, expect } from '@playwright/test';
import { bootAndEnableSemantics, getFlutterText } from '../utils/helpers';

/**
 * Public Terms of Use route (#/termos).
 *
 * The store listing (Play Console requires a reachable policy URL) and
 * promotional material cite this address directly. These specs verify:
 *  1. A visitor opening #/termos reads the full legal document WITHOUT
 *     passing through the boot loader (no vault, no "Entrar" button).
 *  2. "Abrir o app" hands control to the normal boot flow.
 *  3. Reloading keeps the visitor on the Terms — the fragment is part of
 *     the published URL, so F5 must not drop the reader into the app.
 */
test.describe('Termos públicos (#/termos)', () => {
  test('public URL opens the legal document directly', async ({ page }) => {
    await page.goto('/#/termos');
    await bootAndEnableSemantics(page);

    // The document, straight away — no boot loader gate in between.
    await expect(
      page.getByText('1. Sobre o aplicativo e aceitação'),
    ).toBeVisible({ timeout: 30000 });

    // Critical health clauses of a medicine app are present.
    await expect.poll(() => getFlutterText(page)).toContain('192 (SAMU)');

    // The boot flow must NOT have run: no "Entrar" vault button here.
    expect(await page.getByRole('button', { name: 'Entrar' }).count()).toBe(0);
  });

  test('"Abrir o app" enters the real boot flow', async ({ page }) => {
    await page.goto('/#/termos');
    await bootAndEnableSemantics(page);
    await expect(
      page.getByText('1. Sobre o aplicativo e aceitação'),
    ).toBeVisible({ timeout: 30000 });

    await page.getByRole('button', { name: 'Abrir o app' }).click();

    // The BootLoader is the only entry door to the app itself.
    await expect(page.getByRole('button', { name: 'Entrar' })).toBeVisible({
      timeout: 60000,
    });
  });

  test('reload keeps the visitor on the Terms (published URL)', async ({
    page,
  }) => {
    await page.goto('/#/termos');
    await bootAndEnableSemantics(page);
    await expect(
      page.getByText('1. Sobre o aplicativo e aceitação'),
    ).toBeVisible({ timeout: 30000 });

    // F5: the fragment stays in the address bar, so the document reopens.
    await page.reload();
    await bootAndEnableSemantics(page);
    await expect(
      page.getByText('1. Sobre o aplicativo e aceitação'),
    ).toBeVisible({ timeout: 30000 });
  });
});
