import { APIRequestContext, request } from '@playwright/test';

import { ACCOUNTS, devSeedPassword } from './accounts';

const API = process.env.API_BASE_URL ?? 'http://127.0.0.1:8080';

export interface SeededTenant {
  run: string;
  workshopId: string;
  adminEmail: string;
  technicianEmail: string;
  password: string;
  jobId: string | null;
  jobNote: string | null;
}

async function apiLogin(context: APIRequestContext, email: string, password: string) {
  const response = await context.post('/api/v1/auth/login', {
    data: { email, password },
  });
  if (!response.ok()) {
    throw new Error(`login failed for ${email}: ${response.status()} ${await response.text()}`);
  }
  return (await response.json()).accessToken as string;
}

/**
 * Create a fresh FT- tenant through the public API: one workshop, one
 * workshop admin, one technician. A job is attempted when the workshop has a
 * template; when it cannot be created the caller gets `jobId: null` and the
 * exact reason so the edge can be marked rather than silently skipped.
 */
export async function seedTenant(prefix = 'FT-'): Promise<SeededTenant> {
  const run = `${prefix}${Date.now().toString(36).toUpperCase()}`;
  const password = devSeedPassword();
  const context = await request.newContext({ baseURL: API });
  try {
    const platformToken = await apiLogin(context, ACCOUNTS.platform, password);
    const auth = { Authorization: `Bearer ${platformToken}` };

    const workshopResponse = await context.post('/api/v1/platform/workshops', {
      headers: auth,
      data: { name: run, contactEmail: `ops.${run.toLowerCase()}@truereport.test` },
    });
    if (!workshopResponse.ok()) {
      throw new Error(`workshop create failed: ${workshopResponse.status()} ${await workshopResponse.text()}`);
    }
    const workshopId = (await workshopResponse.json()).id as string;

    const adminEmail = `admin.${run.toLowerCase()}@truereport.test`;
    const technicianEmail = `tech.${run.toLowerCase()}@truereport.test`;
    for (const [email, role] of [
      [adminEmail, 'WORKSHOP_ADMIN'],
      [technicianEmail, 'TECHNICIAN'],
    ] as const) {
      const userResponse = await context.post('/api/v1/platform/users', {
        headers: { ...auth, 'Idempotency-Key': crypto.randomUUID() },
        data: {
          email,
          displayName: `${run} ${role === 'TECHNICIAN' ? 'Tech' : 'Admin'}`,
          temporaryPassword: password,
          role,
          workshopId,
        },
      });
      if (!userResponse.ok()) {
        throw new Error(`user create failed (${role}): ${userResponse.status()} ${await userResponse.text()}`);
      }
    }

    let jobId: string | null = null;
    let jobNote: string | null = null;
    try {
      const adminToken = await apiLogin(context, adminEmail, password);
      const templates = await context.get('/api/v1/workshop/templates', {
        headers: { Authorization: `Bearer ${adminToken}` },
      });
      const list = templates.ok() ? await templates.json() : [];
      const template = Array.isArray(list) ? list[0] : null;
      const templateVersionId = template?.versions?.[0]?.id;
      if (!templateVersionId) {
        jobNote = 'workshop has no template to build a job from';
      } else {
        const job = await context.post('/api/v1/workshop/jobs', {
          headers: {
            Authorization: `Bearer ${adminToken}`,
            'Idempotency-Key': crypto.randomUUID(),
          },
          data: {
            templateVersionId,
            customerName: `${run} Owner`,
            customerPhone: '+971500000000',
            vehicleVin: '9BWZZZ377VT123456',
            vehicleMake: 'Toyota',
            vehicleModel: 'Yaris',
            vehicleYear: 2022,
            vehiclePlate: 'FT-1',
            odometerValue: 10,
            odometerUnit: 'KM',
            transmission: 'AUTOMATIC',
            fuelType: 'PETROL',
            preferredLanguage: 'en',
          },
        });
        if (job.ok()) {
          jobId = ((await job.json()) as { id: string }).id;
        } else {
          jobNote = `job create -> ${job.status()}: ${(await job.text()).slice(0, 300)}`;
        }
      }
    } catch (error) {
      jobNote = `job setup error: ${(error as Error).message.slice(0, 300)}`;
    }

    return {
      run,
      workshopId,
      adminEmail,
      technicianEmail,
      password,
      jobId,
      jobNote,
    };
  } finally {
    await context.dispose();
  }
}

/** Best-effort cleanup: disable the seeded users and workshop. */
export async function cleanupTenant(tenant: SeededTenant): Promise<void> {
  const context = await request.newContext({ baseURL: API });
  try {
    const platformToken = await apiLogin(context, ACCOUNTS.platform, tenant.password);
    const auth = { Authorization: `Bearer ${platformToken}` };
    await context.post(`/api/v1/platform/workshops/${tenant.workshopId}/deactivate`, {
      headers: auth,
      data: { reason: 'FULLTEST e2e cleanup' },
    });
  } catch {
    // Cleanup is best effort; the FT- prefix makes leftovers identifiable.
  } finally {
    await context.dispose();
  }
}
