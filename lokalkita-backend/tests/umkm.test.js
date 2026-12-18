import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';
import { createDbClient } from '../database/config/db_client.js';
import { createApp } from '../src/app.js';
import { closeDatabasePool, createDatabasePool } from '../src/config/database.js';
import { loadRuntimeEnv } from '../src/config/env.js';
import { WHATSAPP_CANONICAL_REGEX } from '../src/utils/constants.js';
import { signAccessToken } from '../src/utils/jwt.js';

const MOCK_JWT_CONFIG = Object.freeze({
  secret: 'unit-test-secret-for-lokalkita-phase-5c-umkm-discovery-valid-64b',
  expiresIn: '24h',
  expiresInSeconds: 86400,
  issuer: 'lokalkita-api',
  audience: 'lokalkita-clients',
});

const MOCK_CUSTOMER_ID = '10000000-0000-4000-8000-000000000021';
const MOCK_UMKM_ID = '20000000-0000-4000-8000-000000000021';

function createMockUmkmApp() {
  const app = createApp({
    jwtConfig: MOCK_JWT_CONFIG,
    authUserStore: {
      async createCustomer() {
        throw new Error('unused');
      },
      async findByEmail() {
        return null;
      },
    },
    findUserById: async (id) =>
      id === MOCK_CUSTOMER_ID
        ? {
            id: MOCK_CUSTOMER_ID,
            full_name: 'Customer UMKM',
            email: 'customer.umkm@example.com',
            role: 'CUSTOMER',
            is_active: true,
            created_at: new Date('2026-12-01T00:00:00.000Z'),
          }
        : null,
    umkmService: {
      async listUmkm(query) {
        return {
          items: [],
          meta: { page: query.page, limit: query.limit, total: 0, totalPages: 0 },
        };
      },
      async getUmkmById() {
        return { id: MOCK_UMKM_ID };
      },
      async listUmkmProducts(_id, query) {
        return {
          items: [],
          meta: { page: query.page, limit: query.limit, total: 0, totalPages: 0 },
        };
      },
    },
    rateLimitConfig: { windowMs: 60000, max: 1000 },
  });

  const customerToken = signAccessToken(
    { userId: MOCK_CUSTOMER_ID, role: 'CUSTOMER' },
    MOCK_JWT_CONFIG
  ).accessToken;

  return { app, customerToken };
}

describe('Phase 5C UMKM Discovery — Auth & Input Validation (Mocked Tests)', () => {
  it('1. requires authentication on all 3 UMKM discovery endpoints and rejects invalid UUIDs & query params', async () => {
    const { app, customerToken } = createMockUmkmApp();

    for (const url of [
      '/api/v1/umkm',
      `/api/v1/umkm/${MOCK_UMKM_ID}`,
      `/api/v1/umkm/${MOCK_UMKM_ID}/products`,
    ]) {
      assert.equal((await request(app).get(url)).status, 401);
    }

    const badProfileUuid = await request(app)
      .get('/api/v1/umkm/not-uuid')
      .set('Authorization', `Bearer ${customerToken}`);
    assert.equal(badProfileUuid.status, 400);
    assert.equal(badProfileUuid.body.error.code, 'INVALID_UUID');

    const badProductsUuid = await request(app)
      .get('/api/v1/umkm/not-uuid/products')
      .set('Authorization', `Bearer ${customerToken}`);
    assert.equal(badProductsUuid.status, 400);
    assert.equal(badProductsUuid.body.error.code, 'INVALID_UUID');

    assert.equal(
      (await request(app).get('/api/v1/umkm?district=Invalid').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/umkm?limit=101').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
  });
});

describe('Phase 5C UMKM Discovery — Live PostgreSQL Integration (Supabase lokalkita_app)', () => {
  let pool;
  let app;
  let adminToken;
  const createdProductIds = [];
  const createdUmkmIds = [];

  before(async () => {
    const config = loadRuntimeEnv({ requireDatabase: true, requireJwt: true });
    pool = createDatabasePool(config.database);
    app = createApp({
      corsOrigins: config.corsOrigins,
      pool,
      jwtConfig: config.jwt,
      bcryptRounds: config.bcryptRounds,
      rateLimitConfig: { windowMs: 60000, max: 1000 },
      authRateLimitConfig: { windowMs: 60000, max: 1000 },
    });

    const loginRes = await request(app).post('/api/v1/auth/login').send({
      email: process.env.SEED_ADMIN_EMAIL,
      password: process.env.SEED_ADMIN_PASSWORD,
    });
    assert.equal(loginRes.status, 200);
    adminToken = loginRes.body.data.accessToken;
  });

  after(async () => {
    if (createdProductIds.length > 0 || createdUmkmIds.length > 0) {
      const { client } = await createDbClient({ role: 'migration' });
      try {
        if (createdProductIds.length > 0) {
          await client.query('DELETE FROM public.products WHERE id = ANY($1::uuid[])', [
            createdProductIds,
          ]);
        }
        if (createdUmkmIds.length > 0) {
          await client.query('DELETE FROM public.umkm WHERE id = ANY($1::uuid[])', [
            createdUmkmIds,
          ]);
        }
      } finally {
        await client.end().catch(() => {});
      }
    }
    if (pool) {
      await closeDatabasePool(pool);
    }
  });

  it('2. lists active UMKM with search/district filters, fetches merchant profile, and scopes merchant products strictly', async () => {
    const listRes = await request(app)
      .get('/api/v1/umkm?page=1&limit=20')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listRes.status, 200);
    assert.equal(listRes.body.data.length, 4);
    assert.equal(listRes.body.meta.total, 4);

    // Deterministic alphabetical order by name
    const names = listRes.body.data.map((u) => u.name);
    assert.deepEqual(names, [...names].sort((a, b) => a.localeCompare(b)));

    // Filter by district & search
    const pauhRes = await request(app)
      .get('/api/v1/umkm?district=Pauh&search=uni%20rani')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(pauhRes.status, 200);
    assert.equal(pauhRes.body.data.length, 1);

    const uniRani = pauhRes.body.data[0];
    assert.equal(uniRani.name, 'Dapur Uni Rani');
    assert.equal(uniRani.district, 'Pauh');
    assert.match(uniRani.whatsappNumber, WHATSAPP_CANONICAL_REGEX);
    assert.equal(uniRani.logoUrl, null);
    assert.equal(uniRani.activeProductCount, 2);

    // Profile detail
    const detailRes = await request(app)
      .get(`/api/v1/umkm/${uniRani.id}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(detailRes.status, 200);
    assert.equal(detailRes.body.data.id, uniRani.id);
    assert.equal(detailRes.body.data.whatsappNumber, uniRani.whatsappNumber);
    assert.ok(detailRes.body.data.story.length > 0);
    assert.ok(detailRes.body.data.address.length > 0);

    // Merchant product catalog strictly scoped to Dapur Uni Rani (no cross-merchant products)
    const prodRes = await request(app)
      .get(`/api/v1/umkm/${uniRani.id}/products?page=1&limit=20`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(prodRes.status, 200);
    assert.equal(prodRes.body.data.length, 2);
    assert.ok(prodRes.body.data.every((p) => p.merchant.id === uniRani.id));

    // Missing UMKM UUID -> 404 on both profile & products
    const missingId = '99999999-9999-4999-8999-999999999999';
    assert.equal(
      (await request(app).get(`/api/v1/umkm/${missingId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
    assert.equal(
      (await request(app).get(`/api/v1/umkm/${missingId}/products`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
  });

  it('3. excludes inactive UMKM and inactive products from UMKM discovery and profiles', async () => {
    const suffix = crypto.randomBytes(4).toString('hex');
    const catRes = await pool.query(
      'SELECT id FROM public.categories WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1'
    );
    const categoryId = catRes.rows[0].id;

    // Create synthetic UMKM with null initials (verify derived initials fallback)
    const umkmRes = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: `Kedai Minang ${suffix}`,
        initials: null,
        story: 'Cerita usaha sintetis untuk uji Phase 5C.',
        district: 'Lubuk Begalung',
        address: 'Jl. Lubuk Begalung No. 5C, Padang',
        whatsappNumber: '6281200005533',
      });
    assert.equal(umkmRes.status, 201);
    const umkmId = umkmRes.body.data.id;
    createdUmkmIds.push(umkmId);

    // Active merchant with 0 products -> 200 with empty list on /products
    const emptyProdsRes = await request(app)
      .get(`/api/v1/umkm/${umkmId}/products`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(emptyProdsRes.status, 200);
    assert.deepEqual(emptyProdsRes.body.data, []);

    // Add 1 active and 1 inactive product
    const activeProd = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId,
        categoryId,
        name: `Aktif 5C ${suffix}`,
        description: 'Produk aktif.',
        price: 20000,
        isActive: true,
      });
    assert.equal(activeProd.status, 201);
    createdProductIds.push(activeProd.body.data.id);

    const inactiveProd = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId,
        categoryId,
        name: `Nonaktif 5C ${suffix}`,
        description: 'Produk nonaktif.',
        price: 25000,
        isActive: false,
      });
    assert.equal(inactiveProd.status, 201);
    createdProductIds.push(inactiveProd.body.data.id);

    // Profile shows derived initials "KM" & activeProductCount === 1
    const profileRes = await request(app)
      .get(`/api/v1/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(profileRes.status, 200);
    assert.equal(profileRes.body.data.initials, 'KM');
    assert.equal(profileRes.body.data.activeProductCount, 1);

    // Merchant products returns ONLY the 1 active product
    const mProdsRes = await request(app)
      .get(`/api/v1/umkm/${umkmId}/products`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(mProdsRes.status, 200);
    assert.equal(mProdsRes.body.data.length, 1);
    assert.equal(mProdsRes.body.data[0].id, activeProd.body.data.id);

    // Deactivate UMKM -> hidden from /umkm list, 404 on /umkm/:id and /umkm/:id/products
    await request(app)
      .patch(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });

    const listAfter = await request(app)
      .get(`/api/v1/umkm?search=${encodeURIComponent(suffix)}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listAfter.body.data.length, 0);

    assert.equal(
      (await request(app).get(`/api/v1/umkm/${umkmId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
    assert.equal(
      (await request(app).get(`/api/v1/umkm/${umkmId}/products`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
  });
});
