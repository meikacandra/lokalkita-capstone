import assert from 'node:assert/strict';
import { after, describe, it } from 'node:test';
import request from 'supertest';
import { z } from 'zod';
import { createApp } from '../src/app.js';
import {
  checkDatabaseReadiness,
  closeDatabasePool,
  createDatabasePool,
} from '../src/config/database.js';
import { loadRuntimeEnv, parseCorsOrigins } from '../src/config/env.js';
import { validateRequest } from '../src/middlewares/validate.js';

describe('Phase 3 Express Foundation (Unit & Mocked Dependency Tests)', () => {
  const allowedOrigin = 'http://localhost:5173';

  function buildTestApp({
    checkReadiness = async () => true,
    rateLimitMax = 100,
    mountTestRoutes = null,
  } = {}) {
    return createApp({
      corsOrigins: [allowedOrigin],
      rateLimitConfig: { windowMs: 60_000, max: rateLimitMax },
      checkReadiness,
      mountTestRoutes,
    });
  }

  it('1. GET /api/v1/health returns HTTP 200 with standard API Contract envelope', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/health');

    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.status, 'ok');
    assert.equal(res.body.data.service, 'lokalkita-api');
    assert.equal(Number.isNaN(Date.parse(res.body.data.timestamp)), false);
  });

  it('2. GET /api/v1/health remains HTTP 200 when database dependency is unavailable', async () => {
    const app = buildTestApp({
      checkReadiness: async () => {
        throw new Error('Simulated DB outage');
      },
    });

    const res = await request(app).get('/api/v1/health');
    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.status, 'ok');
  });

  it('3. GET /api/v1/ready returns HTTP 200 when dependency check succeeds', async () => {
    const app = buildTestApp({ checkReadiness: async () => true });
    const res = await request(app).get('/api/v1/ready');

    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.status, 'ready');
    assert.equal(res.body.data.dependencies.database, 'up');
    assert.equal(Number.isNaN(Date.parse(res.body.data.timestamp)), false);
  });

  it('4. GET /api/v1/ready returns HTTP 503 sanitized error when database is unavailable', async () => {
    const app = buildTestApp({
      checkReadiness: async () => {
        throw new Error('postgresql://secret_user:secret_pass@db.internal:5432/postgres refused');
      },
    });

    const res = await request(app).get('/api/v1/ready');
    assert.equal(res.status, 503);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'SERVICE_UNAVAILABLE');
    assert.ok(Array.isArray(res.body.error.details));

    const serialized = JSON.stringify(res.body);
    assert.equal(serialized.includes('secret_user'), false);
    assert.equal(serialized.includes('secret_pass'), false);
    assert.equal(serialized.includes('db.internal'), false);
  });

  it('5. Unknown endpoint returns HTTP 404 NOT_FOUND in standard JSON format', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/does-not-exist');

    assert.equal(res.status, 404);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'NOT_FOUND');
    assert.deepEqual(res.body.error.details, []);
  });

  it('6. Invalid JSON request body returns HTTP 400 INVALID_JSON', async () => {
    const app = buildTestApp({
      mountTestRoutes(expressApp) {
        expressApp.post('/api/v1/_test/echo', (req, res) => res.json({ ok: true, body: req.body }));
      },
    });

    const res = await request(app)
      .post('/api/v1/_test/echo')
      .set('Content-Type', 'application/json')
      .send('{"brokenJson": ');

    assert.equal(res.status, 400);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'INVALID_JSON');
  });

  it('7. Oversized request body (>100kb) returns HTTP 413 PAYLOAD_TOO_LARGE', async () => {
    const app = buildTestApp({
      mountTestRoutes(expressApp) {
        expressApp.post('/api/v1/_test/large', (_req, res) => res.json({ ok: true }));
      },
    });

    const oversizedPayload = JSON.stringify({ filler: 'a'.repeat(120 * 1024) });
    const res = await request(app)
      .post('/api/v1/_test/large')
      .set('Content-Type', 'application/json')
      .send(oversizedPayload);

    assert.equal(res.status, 413);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'PAYLOAD_TOO_LARGE');
  });

  it('8. Security headers are present and x-powered-by is removed', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/health');

    assert.equal(res.status, 200);
    assert.equal(res.headers['x-powered-by'], undefined);
    assert.equal(res.headers['x-content-type-options'], 'nosniff');
    assert.ok(res.headers['content-security-policy']);
  });

  it('9. Allowed browser origin receives CORS Access-Control-Allow-Origin', async () => {
    const app = buildTestApp();
    const res = await request(app)
      .get('/api/v1/health')
      .set('Origin', allowedOrigin);

    assert.equal(res.status, 200);
    assert.equal(res.headers['access-control-allow-origin'], allowedOrigin);
  });

  it('10. Disallowed browser origin is NOT granted CORS Access-Control-Allow-Origin', async () => {
    const app = buildTestApp();
    const res = await request(app)
      .get('/api/v1/health')
      .set('Origin', 'https://untrusted.example.com');

    assert.equal(res.headers['access-control-allow-origin'], undefined);
  });

  it('11. Native Flutter/Postman requests without Origin header succeed', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/health');

    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
  });

  it('12. Global rate limiter returns HTTP 429 RATE_LIMITED in standard JSON format', async () => {
    const app = buildTestApp({ rateLimitMax: 2 });

    const r1 = await request(app).get('/api/v1/health');
    const r2 = await request(app).get('/api/v1/health');
    const r3 = await request(app).get('/api/v1/health');

    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);
    assert.equal(r3.status, 429);
    assert.equal(r3.body.success, false);
    assert.equal(r3.body.error.code, 'RATE_LIMITED');
  });

  it('13. Unexpected errors return HTTP 500 without exposing stack traces or secrets', async () => {
    const app = buildTestApp({
      mountTestRoutes(expressApp) {
        expressApp.get('/api/v1/_test/crash', () => {
          throw new Error('SELECT password_hash FROM users; secret_token_12345');
        });
      },
    });

    const res = await request(app).get('/api/v1/_test/crash');

    assert.equal(res.status, 500);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'INTERNAL_ERROR');
    assert.deepEqual(res.body.error.details, []);

    const bodyText = JSON.stringify(res.body);
    assert.equal(bodyText.includes('password_hash'), false);
    assert.equal(bodyText.includes('secret_token_12345'), false);
    assert.equal(bodyText.includes('at '), false);
  });

  it('14. Reusable Zod validation middleware formats 400 VALIDATION_ERROR details', async () => {
    const sampleBodySchema = z
      .object({
        name: z.string().trim().min(2, 'Nama minimal 2 karakter.'),
      })
      .strict();

    const app = buildTestApp({
      mountTestRoutes(expressApp) {
        expressApp.post(
          '/api/v1/_test/validate',
          validateRequest({ body: sampleBodySchema }),
          (req, res) => res.json({ success: true, data: req.body })
        );
      },
    });

    const res = await request(app)
      .post('/api/v1/_test/validate')
      .send({ name: 'A' });

    assert.equal(res.status, 400);
    assert.equal(res.body.success, false);
    assert.equal(res.body.error.code, 'VALIDATION_ERROR');
    assert.equal(res.body.error.details.length, 1);
    assert.equal(res.body.error.details[0].field, 'name');
  });

  it('15. parseCorsOrigins rejects wildcard "*" and accepts valid origins', () => {
    assert.throws(() => parseCorsOrigins('*'), /wildcard/i);
    assert.deepEqual(parseCorsOrigins('http://localhost:5173, https://lokalkita.id/'), [
      'http://localhost:5173',
      'https://lokalkita.id',
    ]);
  });
});

describe('Phase 3 Live Runtime Database Integration (Supabase lokalkita_app)', () => {
  const config = loadRuntimeEnv({ requireDatabase: true, requireJwt: false });
  const pool = createDatabasePool(config.database);
  const app = createApp({
    corsOrigins: config.corsOrigins,
    rateLimitConfig: config.rateLimit,
    checkReadiness: () => checkDatabaseReadiness(pool),
  });

  after(async () => {
    await closeDatabasePool(pool);
  });

  it('16. GET /api/v1/ready returns HTTP 200 using real Supabase runtime pool', async () => {
    const res = await request(app).get('/api/v1/ready');

    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.status, 'ready');
    assert.equal(res.body.data.dependencies.database, 'up');
  });

  it('17. Runtime pool uses restricted role lokalkita_app and reads core business tables', async () => {
    const roleRes = await pool.query('SELECT current_user AS db_role');
    assert.equal(roleRes.rows[0].db_role, 'lokalkita_app');

    const countsRes = await pool.query(`
      SELECT
        (SELECT COUNT(*)::int FROM public.categories) AS categories_count,
        (SELECT COUNT(*)::int FROM public.umkm) AS umkm_count,
        (SELECT COUNT(*)::int FROM public.products) AS products_count,
        (SELECT COUNT(*)::int FROM public.users) AS users_count
    `);
    const counts = countsRes.rows[0];
    assert.ok(counts.categories_count >= 5);
    assert.ok(counts.umkm_count >= 4);
    assert.ok(counts.products_count >= 6);
    assert.ok(counts.users_count >= 1);
  });
});
