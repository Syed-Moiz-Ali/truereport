import { Page } from '@playwright/test';
import fs from 'node:fs';
import path from 'node:path';

import { fill, tap } from './semantics';

/** Dev accounts seeded by DevDataInitializer (truereport.test domain). */
export const ACCOUNTS = {
  platform: 'platform@truereport.test',
  platformB: 'platform.b@truereport.test',
  workshop: 'admin.a@truereport.test',
  workshopB: 'admin.b@truereport.test',
  technician: 'tech.a@truereport.test',
} as const;

export type Role = keyof typeof ACCOUNTS;

/**
 * The dev seed password, read from the gitignored server/.env.local.
 * Never logged, never committed.
 */
export function devSeedPassword(): string {
  const envFile = path.resolve(__dirname, '../../../server/.env.local');
  const match = fs
    .readFileSync(envFile, 'utf-8')
    .match(/DEV_SEED_PASSWORD=([^\r\n]+)/);
  if (!match) {
    throw new Error(`DEV_SEED_PASSWORD not found in ${envFile}`);
  }
  return match[1].trim().replace(/^["']|["']$/g, '');
}

/** Sign in through the app's semantics tree. */
export async function loginAs(page: Page, role: Role): Promise<void> {
  await fill(page, /e-?mail/i, ACCOUNTS[role]);
  await fill(page, /password|contraseña|mot de passe|كلمة المرور/i, devSeedPassword());
  await tap(page, { role: 'button', label: /sign in|log in|iniciar sesión|connexion|تسجيل الدخول/i });
  await page.waitForTimeout(1500);
}
