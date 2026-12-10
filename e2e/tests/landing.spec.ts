import { test, expect } from '@playwright/test';
import {
  bootAndEnableSemantics,
  ensureCookieConsentAccepted,
  getFlutterText,
} from '../utils/helpers';

/**
 * Landing page (#/landing) — public promotion route.
 *
 * A visitor arriving from a shared link (social post, WhatsApp, digital
 * card) lands on the presentation page instead of the boot loader. These
 * specs verify:
 *  1. The landing renders (hero + honest product copy: local data, no
 *     account, AI as an auxiliary tool, medical disclaimer).
 *  2. "Abrir o app" hands control back to the normal boot flow (the
 *     BootLoader with its "Entrar" button).
 *  3. The footer opens the full Terms of Use document.
 *
 * Content assertions away from the viewport use getFlutterText().poll:
 * the landing builds its whole column (SingleChildScrollView) so every text
 * exists in the semantics tree, but the Terms screen uses a lazy ListView,
 * so we wheel-scroll before asserting its tail sections.
 */

test.describe('Landing (#/landing)', () => {
  test('public link shows the presentation page with honest product copy', async ({
    page,
  }) => {
    await page.goto('/#/landing');
    await bootAndEnableSemantics(page);

    // Hero — the first thing a visitor reads.
    await expect(page.getByText('Seus remédios, na hora certa.')).toBeVisible({
      timeout: 30000,
    });
    // Privacy stance, stated as it really works today.
    await expect.poll(() => getFlutterText(page)).toContain('sem conta e sem rastreamento');
    // Features and FAQ are built (SingleChildScrollView builds everything).
    await expect.poll(() => getFlutterText(page)).toContain('Receita lida por IA');
    await expect.poll(() => getFlutterText(page)).toContain('Preciso criar conta?');
    // Medical disclaimer, mandatory for a medicine app.
    await expect.poll(() => getFlutterText(page)).toContain('Aviso de saúde');
    await expect.poll(() => getFlutterText(page)).toContain('192 (SAMU)');
    // No sync/account promises that the product does not fulfill yet.
    expect(await getFlutterText(page)).not.toContain('sincronização automática');
  });

  test('"Abrir o app" enters the real boot flow', async ({ page }) => {
    await page.goto('/#/landing');
    await bootAndEnableSemantics(page);
    await expect(page.getByText('Seus remédios, na hora certa.')).toBeVisible({
      timeout: 30000,
    });

    // Cookie banner rides over the landing until decided — answer it so it
    // cannot overlay the CTA.
    await ensureCookieConsentAccepted(page);

    await page.getByRole('button', { name: 'Abrir o app' }).first().click();

    // The BootLoader is the only entry door to the app itself.
    await expect(page.getByRole('button', { name: 'Entrar' })).toBeVisible({
      timeout: 60000,
    });
  });

  test('footer opens the Terms of Use document', async ({ page }) => {
    await page.goto('/#/landing');
    await bootAndEnableSemantics(page);
    await ensureCookieConsentAccepted(page);
    await expect(page.getByText('Seus remédios, na hora certa.')).toBeVisible({
      timeout: 30000,
    });

    await page.getByRole('button', { name: 'Termos de Uso' }).click();

    // Full legal document, starting at the top.
    await expect(
      page.getByText('1. Sobre o aplicativo e aceitação'),
    ).toBeVisible({ timeout: 30000 });

    // Tail sections: wheel-scroll so the lazy ListView builds them.
    await page.mouse.move(640, 360);
    await page.mouse.wheel(0, 3000);
    await page.waitForTimeout(500);
    await expect.poll(() => getFlutterText(page)).toContain('12. Legislação e foro');
    await expect.poll(() => getFlutterText(page)).toContain('art. 49 do CDC');
  });
});
