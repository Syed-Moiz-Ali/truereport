import { Page, request } from '@playwright/test';

import { ACCOUNTS, Role, devSeedPassword } from './accounts';

const API = process.env.API_BASE_URL ?? 'http://127.0.0.1:8080';

const toBase64 = (bytes: Uint8Array) => Buffer.from(bytes).toString('base64');

/**
 * Inject a signed-in session before the app boots.
 *
 * The apps persist the session through flutter_secure_storage. On web
 * (flutter_secure_storage_web 2.1.1) that means:
 *   localStorage['FlutterSecureStorage'] = base64(raw AES-GCM-256 key)
 *   localStorage['FlutterSecureStorage.truereport.session'] =
 *       base64(iv12) + '.' + base64(ciphertext)
 * We obtain a real session from the API, encrypt it here in Node (WebCrypto
 * is a global in Node 24) and write exactly those two keys from a
 * synchronous init script, so the app restores the session on first frame
 * instead of typing into canvas fields.
 */
export async function injectSession(page: Page, role: Role): Promise<void> {
  const password = devSeedPassword();
  const context = await request.newContext({ baseURL: API });
  let sessionJson: string;
  try {
    const response = await context.post('/api/v1/auth/login', {
      data: { email: ACCOUNTS[role], password },
    });
    if (!response.ok()) {
      throw new Error(
        `login failed for ${role}: ${response.status()} ${await response.text()}`,
      );
    }
    sessionJson = JSON.stringify(await response.json());
  } finally {
    await context.dispose();
  }

  const key = await crypto.subtle.generateKey(
    { name: 'AES-GCM', length: 256 },
    true,
    ['encrypt', 'decrypt'],
  );
  const rawKey = new Uint8Array(await crypto.subtle.exportKey('raw', key));
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ciphertext = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: 'AES-GCM', iv },
      key,
      new TextEncoder().encode(sessionJson),
    ),
  );

  const keyB64 = toBase64(rawKey);
  const valueB64 = `${toBase64(iv)}.${toBase64(ciphertext)}`;
  await page.addInitScript(
    ({ keyValue, stored }: { keyValue: string; stored: string }) => {
      localStorage.setItem('FlutterSecureStorage', keyValue);
      localStorage.setItem('FlutterSecureStorage.truereport.session', stored);
    },
    { keyValue: keyB64, stored: valueB64 },
  );
}
