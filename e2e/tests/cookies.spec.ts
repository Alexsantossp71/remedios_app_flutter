import { test, expect } from '@playwright/test';
import { bootAndEnableSemantics } from '../utils/helpers';

/**
 * Cookie consent banner (LGPD/GDPR).
 *
 * On the FIRST visit the banner rides on top of the boot screen and asks the
 * visitor to agree with cookies/local storage ("Aceitar todos") or keep only
 * the strictly necessary storage ("Apenas essenciais"). The decision is
 * stored in localStorage (shared_preferences web key "flutter.
 * cookie_consent_v1") and the banner never comes back for that context.
 *
 * Each Playwright test gets a fresh browser context, so every test here
 * walks a real first visit. These specs drive the banner directly (they do
 * NOT use waitForAppReady, whose shared helper auto-accepts).
 */

test.describe('Cookie consent banner', () => {
  test('asks on the first visit and accepting persists the decision', async ({
    page,
  }) => {
    await page.goto('/');
    await bootAndEnableSemantics(page);

    // The banner is up on the boot screen with the two choices.
    const accept = page.getByRole('button', { name: 'Aceitar todos' });
    await expect(accept).toBeVisible({ timeout: 30000 });
    await expect(
      page.getByRole('button', { name: 'Apenas essenciais' }),
    ).toBeVisible();
    // It is honest about what is stored and what is not.
    await expect(
      page.getByText(/Não usamos cookies de publicidade/),
    ).toBeVisible();

    await accept.click();

    // Decision recorded in localStorage; banner gone (boot screen still up).
    await expect
      .poll(() =>
        page.evaluate(() => localStorage.getItem('flutter.cookie_consent_v1')),
      )
      .toBe('accepted');
    await expect(accept).toHaveCount(0);
    await expect(
      page.getByRole('button', { name: 'Entrar' }).first(),
    ).toBeVisible({ timeout: 20000 });

    // Reload: returning context — the banner does not come back.
    await page.reload();
    await bootAndEnableSemantics(page);
    await expect(
      page.getByRole('button', { name: 'Aceitar todos' }),
    ).toHaveCount(0);
  });

  test('declining keeps only essential storage and also persists', async ({
    page,
  }) => {
    await page.goto('/');
    await bootAndEnableSemantics(page);

    const essential = page.getByRole('button', { name: 'Apenas essenciais' });
    await expect(essential).toBeVisible({ timeout: 30000 });

    // "Ver detalhes" expands the categories before deciding.
    await page.getByRole('button', { name: 'Ver detalhes' }).click();
    await expect(page.getByText(/Estritamente necessários/)).toBeVisible();
    await expect(page.getByText(/Relatórios de erro/)).toBeVisible();

    await essential.click();

    await expect
      .poll(() =>
        page.evaluate(() => localStorage.getItem('flutter.cookie_consent_v1')),
      )
      .toBe('essential');
    await expect(essential).toHaveCount(0);

    // Reload: declined state persists, no re-ask.
    await page.reload();
    await bootAndEnableSemantics(page);
    await expect(
      page.getByRole('button', { name: 'Apenas essenciais' }),
    ).toHaveCount(0);
  });
});
