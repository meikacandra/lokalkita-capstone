import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';
import { createDbClient } from '../database/config/db_client.js';
import { createApp } from '../src/app.js';
import { closeDatabasePool, createDatabasePool } from '../src/config/database.js';
import { loadRuntimeEnv } from '../src/config/env.js';
import { AppError } from '../src/utils/app_error.js';
import { signAccessToken } from '../src/utils/jwt.js';

const MOCK_JWT_CONFIG = Object.freeze({
  secret: 'unit-test-secret-for-lokalkita-phase-5-admin-validation-only-64b',
  expiresIn: '24h',
  expiresInSeconds: 86400,
  issuer: 'lokalkita-api',
  audience: 'lokalkita-clients',
});

const MOCK_ADMIN_ID = '10000000-0000-4000-8000-000000000001';
const MOCK_CUSTOMER_ID = '10000000-0000-4000-8000-000000000002';
const MOCK_UMKM_ID = '20000000-0000-4000-8000-000000000001';
const MOCK_CATEGORY_ID = '30000000-0000-4000-8000-000000000001';
const MOCK_PRODUCT_ID = '40000000-0000-4000-8000-000000000001';

function createMockAdminApp(overrides = {}) {
  const usersById = new Map([
    [
      MOCK_ADMIN_ID,
      {
        id: MOCK_ADMIN_ID,
        full_name: 'Admin Mock',
        email: 'admin.mock@example.com',
        role: 'ADMIN',
        is_active: true,
        created_at: new Date('2026-12-01T00:00:00.000Z'),
      },
    ],
    [
      MOCK_CUSTOMER_ID,
      {
        id: MOCK_CUSTOMER_ID,
        full_name: 'Customer Mock',
        email: 'customer.mock@example.com',
        role: 'CUSTOMER',
        is_active: true,
        created_at: new Date('2026-12-01T00:00:00.000Z'),
      },
    ],
  ]);

  const defaultAdminService = {
    async listUmkm(query) {
      return { items: [], meta: { page: query.page, limit: query.limit, total: 0, totalPages: 0 } };
    },
    async createUmkm(payload) {
      return {
        id: MOCK_UMKM_ID,
        ...payload,
        initials: payload.initials || 'UM',
        createdAt: '2026-12-18T00:00:00.000Z',
        updatedAt: '2026-12-18T00:00:00.000Z',
      };
    },
    async getUmkmById() {
      throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
    },
    async updateUmkm(id, patch) {
      return { id, ...patch, updatedAt: '2026-12-18T00:01:00.000Z' };
    },
    async listProducts(query) {
      return { items: [], meta: { page: query.page, limit: query.limit, total: 0, totalPages: 0 } };
    },
    async createProduct(payload) {
      return { id: MOCK_PRODUCT_ID, ...payload };
    },
    async getProductById() {
      throw new AppError(404, 'NOT_FOUND', 'Produk tidak ditemukan.');
    },
    async updateProduct(id, patch) {
      return { id, ...patch };
    },
    ...overrides,
  };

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
    findUserById: async (id) => usersById.get(id) || null,
    adminService: defaultAdminService,
    rateLimitConfig: { windowMs: 60000, max: 1000 },
  });

  const adminToken = signAccessToken(
    { userId: MOCK_ADMIN_ID, role: 'ADMIN' },
    MOCK_JWT_CONFIG
  ).accessToken;
  const customerToken = signAccessToken(
    { userId: MOCK_CUSTOMER_ID, role: 'CUSTOMER' },
    MOCK_JWT_CONFIG
  ).accessToken;

  return { app, adminToken, customerToken };
}

describe('Phase 5A Admin CRUD — Authorization & Input Validation (Mocked Tests)', () => {
  it('1. rejects unauthenticated requests (401) and CUSTOMER requests (403) across all 8 Admin endpoints', async () => {
    const { app, customerToken } = createMockAdminApp();
    const endpoints = [
      ['get', '/api/v1/admin/umkm'],
      ['post', '/api/v1/admin/umkm'],
      ['get', `/api/v1/admin/umkm/${MOCK_UMKM_ID}`],
      ['patch', `/api/v1/admin/umkm/${MOCK_UMKM_ID}`],
      ['get', '/api/v1/admin/products'],
      ['post', '/api/v1/admin/products'],
      ['get', `/api/v1/admin/products/${MOCK_PRODUCT_ID}`],
      ['patch', `/api/v1/admin/products/${MOCK_PRODUCT_ID}`],
    ];

    for (const [method, url] of endpoints) {
      const noAuth = await request(app)[method](url);
      assert.equal(noAuth.status, 401, `${method.toUpperCase()} ${url} must require auth`);

      const custAuth = await request(app)[method](url)
        .set('Authorization', `Bearer ${customerToken}`);
      assert.equal(custAuth.status, 403, `${method.toUpperCase()} ${url} must reject CUSTOMER`);
      assert.equal(custAuth.body.error.code, 'FORBIDDEN');
    }
  });

  it('2. validates Admin UMKM input: normalizes 08... -> 628..., rejects invalid district, WhatsApp, URL, and unknown/protected fields', async () => {
    let capturedPayload = null;
    const { app, adminToken } = createMockAdminApp({
      async createUmkm(payload) {
        capturedPayload = payload;
        return { id: MOCK_UMKM_ID, ...payload };
      },
    });

    // Valid local 08... normalized to 628...
    const validRes = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: 'Usaha Contoh Padang',
        initials: 'uc',
        story: 'Cerita usaha contoh untuk validasi.',
        district: 'Pauh',
        address: 'Jl. Contoh No. 12, Padang',
        whatsappNumber: '081200000099',
        logoUrl: null,
      });
    assert.equal(validRes.status, 201);
    assert.equal(capturedPayload.whatsappNumber, '6281200000099');
    assert.equal(capturedPayload.initials, 'UC');

    // Invalid district (with Kec. prefix)
    const badDistrict = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: 'Usaha Contoh',
        story: 'Cerita usaha.',
        district: 'Kec. Pauh',
        address: 'Jl. Contoh No. 12, Padang',
        whatsappNumber: '6281200000099',
      });
    assert.equal(badDistrict.status, 400);
    assert.equal(badDistrict.body.error.code, 'VALIDATION_ERROR');

    // Invalid WhatsApp formats (+62, spaces, too short, >15 digits, letters)
    for (const badWa of ['+6281200000099', '62 812 0000 0099', '6281234', '62812345678901234', '62812abc9999']) {
      const res = await request(app)
        .post('/api/v1/admin/umkm')
        .set('Authorization', `Bearer ${adminToken}`)
        .send({
          name: 'Usaha Contoh',
          story: 'Cerita usaha.',
          district: 'Pauh',
          address: 'Jl. Contoh No. 12, Padang',
          whatsappNumber: badWa,
        });
      assert.equal(res.status, 400, `WhatsApp "${badWa}" must be rejected`);
    }

    // Reject javascript:/data: logoUrl and unknown/protected fields
    const badUrl = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: 'Usaha Contoh',
        story: 'Cerita usaha.',
        district: 'Pauh',
        address: 'Jl. Contoh No. 12, Padang',
        whatsappNumber: '6281200000099',
        logoUrl: 'data:image/png;base64,AAAA',
      });
    assert.equal(badUrl.status, 400);

    const unknownField = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        id: MOCK_UMKM_ID,
        name: 'Usaha Contoh',
        story: 'Cerita usaha.',
        district: 'Pauh',
        address: 'Jl. Contoh No. 12, Padang',
        whatsappNumber: '6281200000099',
      });
    assert.equal(unknownField.status, 400);

    // Invalid UUID param -> 400 INVALID_UUID
    const badUuid = await request(app)
      .get('/api/v1/admin/umkm/not-a-uuid')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(badUuid.status, 400);
    assert.equal(badUuid.body.error.code, 'INVALID_UUID');

    // Empty PATCH body rejected
    const emptyPatch = await request(app)
      .patch(`/api/v1/admin/umkm/${MOCK_UMKM_ID}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({});
    assert.equal(emptyPatch.status, 400);
  });

  it('3. validates Admin Product input: rejects invalid price, availability status, UUIDs, protected fields, and bad pagination', async () => {
    const { app, adminToken } = createMockAdminApp();

    // Invalid prices: 0, negative, float, string, > 100000000
    for (const badPrice of [0, -1000, 15000.5, '45000', 100000001]) {
      const res = await request(app)
        .post('/api/v1/admin/products')
        .set('Authorization', `Bearer ${adminToken}`)
        .send({
          umkmId: MOCK_UMKM_ID,
          categoryId: MOCK_CATEGORY_ID,
          name: 'Produk Uji',
          description: 'Deskripsi uji.',
          price: badPrice,
          unit: 'kotak',
        });
      assert.equal(res.status, 400, `Price ${JSON.stringify(badPrice)} must be rejected`);
    }

    // Invalid availabilityStatus
    const badStatus = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId: MOCK_UMKM_ID,
        categoryId: MOCK_CATEGORY_ID,
        name: 'Produk Uji',
        description: 'Deskripsi uji.',
        price: 25000,
        availabilityStatus: 'AVAILABLE',
      });
    assert.equal(badStatus.status, 400);

    // Protected field umkmId & availabilityUpdatedAt rejected on PATCH
    const badPatchUmkm = await request(app)
      .patch(`/api/v1/admin/products/${MOCK_PRODUCT_ID}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ umkmId: MOCK_UMKM_ID });
    assert.equal(badPatchUmkm.status, 400);

    const badPatchTs = await request(app)
      .patch(`/api/v1/admin/products/${MOCK_PRODUCT_ID}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ availabilityUpdatedAt: '2026-12-18T00:00:00.000Z' });
    assert.equal(badPatchTs.status, 400);

    // Invalid UUID on product detail & bad pagination
    const badProdUuid = await request(app)
      .get('/api/v1/admin/products/12345')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(badProdUuid.status, 400);
    assert.equal(badProdUuid.body.error.code, 'INVALID_UUID');

    const badPaging = await request(app)
      .get('/api/v1/admin/products?page=0&limit=101')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(badPaging.status, 400);
  });
});

describe('Phase 5A Admin CRUD — Live PostgreSQL Integration (Supabase lokalkita_app)', () => {
  let pool;
  let app;
  let adminToken;
  let existingCategoryId;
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
    assert.equal(loginRes.status, 200, 'Internal ADMIN login must succeed');
    assert.equal(loginRes.body.data.user.role, 'ADMIN');
    adminToken = loginRes.body.data.accessToken;

    const catRes = await pool.query(
      'SELECT id FROM public.categories WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1'
    );
    assert.ok(catRes.rows.length > 0, 'At least 1 active seeded category must exist');
    existingCategoryId = catRes.rows[0].id;
  });

  after(async () => {
    // Isolated cleanup of ONLY records created by this test run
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

  it('4. executes full live Admin UMKM & Product lifecycle, availability timestamp rules, and inactive reference guards', async () => {
    const suffix = crypto.randomBytes(4).toString('hex');

    // A. Create UMKM (with 08... normalization)
    const createUmkmRes = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: `UMKM Uji 5A ${suffix}`,
        initials: 'U5',
        story: 'UMKM sintetis terisolasi untuk verifikasi Phase 5A.',
        district: 'Kuranji',
        address: 'Jl. Uji Integrasi No. 5A, Kuranji, Padang',
        whatsappNumber: '081200005501',
        logoUrl: null,
      });
    assert.equal(createUmkmRes.status, 201);
    assert.equal(createUmkmRes.body.success, true);
    assert.equal(createUmkmRes.body.data.whatsappNumber, '6281200005501');
    assert.equal(createUmkmRes.body.data.isActive, true);
    const umkmId = createUmkmRes.body.data.id;
    createdUmkmIds.push(umkmId);

    // B. Get UMKM detail & paginated list
    const getUmkmRes = await request(app)
      .get(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(getUmkmRes.status, 200);
    assert.equal(getUmkmRes.body.data.id, umkmId);
    assert.equal(getUmkmRes.body.data.productCount, 0);

    const listUmkmRes = await request(app)
      .get(`/api/v1/admin/umkm?search=${encodeURIComponent(suffix)}&page=1&limit=10`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listUmkmRes.status, 200);
    assert.equal(listUmkmRes.body.data.length, 1);
    assert.equal(listUmkmRes.body.meta.total, 1);

    // C. Update UMKM
    const patchUmkmRes = await request(app)
      .patch(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ district: 'Padang Timur', whatsappNumber: '6281200005502' });
    assert.equal(patchUmkmRes.status, 200);
    assert.equal(patchUmkmRes.body.data.district, 'Padang Timur');
    assert.equal(patchUmkmRes.body.data.whatsappNumber, '6281200005502');

    // D. Create Product with non-existent reference -> 404
    const missingRefRes = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId: '99999999-9999-4999-8999-999999999999',
        categoryId: existingCategoryId,
        name: `Produk Hilang ${suffix}`,
        description: 'Tidak boleh dibuat.',
        price: 15000,
      });
    assert.equal(missingRefRes.status, 404);
    assert.equal(missingRefRes.body.error.code, 'NOT_FOUND');

    // E. Create valid Product
    const createProdRes = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId,
        categoryId: existingCategoryId,
        name: `Produk Uji 5A ${suffix}`,
        description: 'Deskripsi awal produk uji Phase 5A.',
        price: 32000,
        unit: 'bungkus',
        imageUrl: null,
        availabilityStatus: 'READY_STOCK',
      });
    assert.equal(createProdRes.status, 201);
    assert.equal(createProdRes.body.data.price, 32000);
    assert.equal(typeof createProdRes.body.data.price, 'number');
    assert.equal(createProdRes.body.data.unit, 'bungkus');
    assert.equal(createProdRes.body.data.availabilityStatus, 'READY_STOCK');
    const productId = createProdRes.body.data.id;
    createdProductIds.push(productId);
    const initialAvailTs = createProdRes.body.data.availabilityUpdatedAt;
    const initialUpdatedTs = createProdRes.body.data.updatedAt;

    // F. Get Product detail & list
    const getProdRes = await request(app)
      .get(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(getProdRes.status, 200);
    assert.equal(getProdRes.body.data.merchant.id, umkmId);

    const listProdRes = await request(app)
      .get(`/api/v1/admin/products?umkmId=${umkmId}&page=1&limit=10`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listProdRes.status, 200);
    assert.equal(listProdRes.body.data.length, 1);

    // G. Unrelated edit (description) MUST update updatedAt but NOT availabilityUpdatedAt
    await new Promise((r) => setTimeout(r, 30));
    const descEditRes = await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ description: 'Deskripsi diperbarui tanpa ubah ketersediaan.' });
    assert.equal(descEditRes.status, 200);
    assert.equal(descEditRes.body.data.availabilityUpdatedAt, initialAvailTs);
    assert.ok(new Date(descEditRes.body.data.updatedAt) > new Date(initialUpdatedTs));

    // H. Status change MUST update availabilityUpdatedAt
    await new Promise((r) => setTimeout(r, 30));
    const statusChangeRes = await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ availabilityStatus: 'LIMITED_STOCK' });
    assert.equal(statusChangeRes.status, 200);
    assert.equal(statusChangeRes.body.data.availabilityStatus, 'LIMITED_STOCK');
    const changedAvailTs = statusChangeRes.body.data.availabilityUpdatedAt;
    assert.ok(new Date(changedAvailTs) > new Date(initialAvailTs));

    // I. Explicit confirmation of SAME status MUST also update availabilityUpdatedAt
    await new Promise((r) => setTimeout(r, 30));
    const confirmRes = await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ availabilityStatus: 'LIMITED_STOCK', confirmAvailability: true });
    assert.equal(confirmRes.status, 200);
    assert.ok(new Date(confirmRes.body.data.availabilityUpdatedAt) > new Date(changedAvailTs));

    // J. Deactivate product & UMKM; verify 422 INACTIVE_REFERENCE guards
    const deactProdRes = await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });
    assert.equal(deactProdRes.status, 200);
    assert.equal(deactProdRes.body.data.isActive, false);

    const deactUmkmRes = await request(app)
      .patch(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });
    assert.equal(deactUmkmRes.status, 200);
    assert.equal(deactUmkmRes.body.data.isActive, false);

    // Creating product on inactive UMKM -> 422 INACTIVE_REFERENCE
    const inactiveCreateRes = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId,
        categoryId: existingCategoryId,
        name: `Produk Nonaktif ${suffix}`,
        description: 'Tidak boleh dibuat pada UMKM nonaktif.',
        price: 10000,
      });
    assert.equal(inactiveCreateRes.status, 422);
    assert.equal(inactiveCreateRes.body.error.code, 'INACTIVE_REFERENCE');

    // Reactivating product while parent UMKM is inactive -> 422 INACTIVE_REFERENCE
    const reactivateBlocked = await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: true });
    assert.equal(reactivateBlocked.status, 422);
    assert.equal(reactivateBlocked.body.error.code, 'INACTIVE_REFERENCE');

    // Admin can still inspect inactive UMKM & inactive product
    const listInactiveRes = await request(app)
      .get(`/api/v1/admin/umkm?isActive=false&search=${encodeURIComponent(suffix)}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listInactiveRes.status, 200);
    assert.equal(listInactiveRes.body.data.length, 1);

    // Ensure no password hash anywhere
    assert.ok(!JSON.stringify(listInactiveRes.body).includes('password_hash'));
    assert.ok(!JSON.stringify(getProdRes.body).includes('password_hash'));
  });
});
