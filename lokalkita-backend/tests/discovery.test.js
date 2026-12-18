import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';
import { createDbClient } from '../database/config/db_client.js';
import { createApp } from '../src/app.js';
import { closeDatabasePool, createDatabasePool } from '../src/config/database.js';
import { loadRuntimeEnv } from '../src/config/env.js';
import { PADANG_DISTRICTS } from '../src/utils/constants.js';
import { signAccessToken } from '../src/utils/jwt.js';

const MOCK_JWT_CONFIG = Object.freeze({
  secret: 'unit-test-secret-for-lokalkita-phase-5b-discovery-validation-64b',
  expiresIn: '24h',
  expiresInSeconds: 86400,
  issuer: 'lokalkita-api',
  audience: 'lokalkita-clients',
});

const MOCK_CUSTOMER_ID = '10000000-0000-4000-8000-000000000011';
const MOCK_PRODUCT_ID = '40000000-0000-4000-8000-000000000011';

function createMockDiscoveryApp(serviceOverrides = {}) {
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
            full_name: 'Customer Discovery',
            email: 'customer.disc@example.com',
            role: 'CUSTOMER',
            is_active: true,
            created_at: new Date('2026-12-01T00:00:00.000Z'),
          }
        : null,
    discoveryService: {
      async getHome() {
        return {
          featuredDistrict: null,
          featuredMerchant: null,
          categories: [],
          featuredProducts: [],
        };
      },
      async listProducts(query) {
        return {
          items: [],
          meta: { page: query.page, limit: query.limit, total: 0, totalPages: 0 },
        };
      },
      async getProductById() {
        return { id: MOCK_PRODUCT_ID };
      },
      async listCategories() {
        return [];
      },
      async listDistricts() {
        return PADANG_DISTRICTS.map((name) => ({
          name,
          activeMerchantCount: 0,
          activeProductCount: 0,
        }));
      },
      ...serviceOverrides,
    },
    rateLimitConfig: { windowMs: 60000, max: 1000 },
  });

  const customerToken = signAccessToken(
    { userId: MOCK_CUSTOMER_ID, role: 'CUSTOMER' },
    MOCK_JWT_CONFIG
  ).accessToken;

  return { app, customerToken };
}

describe('Phase 5B Product Discovery — Auth, Validation, and Empty State (Mocked Tests)', () => {
  it('1. requires authentication on all 5 Phase 5B discovery endpoints', async () => {
    const { app } = createMockDiscoveryApp();
    const urls = [
      '/api/v1/home',
      '/api/v1/products',
      `/api/v1/products/${MOCK_PRODUCT_ID}`,
      '/api/v1/categories',
      '/api/v1/districts',
    ];

    for (const url of urls) {
      const res = await request(app).get(url);
      assert.equal(res.status, 401, `GET ${url} must require Bearer JWT`);
    }
  });

  it('2. handles empty homepage dataset gracefully and validates query/path params strictly', async () => {
    const { app, customerToken } = createMockDiscoveryApp();

    const emptyHome = await request(app)
      .get('/api/v1/home')
      .set('Authorization', `Bearer ${customerToken}`);
    assert.equal(emptyHome.status, 200);
    assert.equal(emptyHome.body.data.featuredDistrict, null);
    assert.equal(emptyHome.body.data.featuredMerchant, null);
    assert.deepEqual(emptyHome.body.data.categories, []);
    assert.deepEqual(emptyHome.body.data.featuredProducts, []);

    // Reject invalid query parameters
    assert.equal(
      (await request(app).get('/api/v1/home?featuredLimit=0').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/home?featuredLimit=21').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/products?page=0').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/products?limit=101').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/products?district=Kec.%20Pauh').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/products?categoryId=not-a-uuid').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );
    assert.equal(
      (await request(app).get('/api/v1/districts?onlyWithProducts=yes').set('Authorization', `Bearer ${customerToken}`)).status,
      400
    );

    const badUuid = await request(app)
      .get('/api/v1/products/bad-id')
      .set('Authorization', `Bearer ${customerToken}`);
    assert.equal(badUuid.status, 400);
    assert.equal(badUuid.body.error.code, 'INVALID_UUID');
  });
});

describe('Phase 5B Product Discovery — Live PostgreSQL Integration (Supabase lokalkita_app)', () => {
  let pool;
  let app;
  let adminToken;
  const createdProductIds = [];
  const createdUmkmIds = [];
  const createdCategoryIds = [];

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
    if (
      createdProductIds.length > 0 ||
      createdUmkmIds.length > 0 ||
      createdCategoryIds.length > 0
    ) {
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
        if (createdCategoryIds.length > 0) {
          await client.query('DELETE FROM public.categories WHERE id = ANY($1::uuid[])', [
            createdCategoryIds,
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

  it('3. verifies /home, /categories, and /districts against live Supabase dataset', async () => {
    const homeRes = await request(app)
      .get('/api/v1/home?featuredLimit=6')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(homeRes.status, 200);
    assert.equal(homeRes.body.success, true);
    assert.ok(homeRes.body.data.featuredDistrict !== null);
    assert.ok(homeRes.body.data.featuredMerchant !== null);
    assert.ok(homeRes.body.data.categories.length >= 5);
    assert.ok(homeRes.body.data.featuredProducts.length >= 4);

    const catRes = await request(app)
      .get('/api/v1/categories')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(catRes.status, 200);
    assert.equal(catRes.body.data.length, 5);
    assert.ok(catRes.body.data.every((c) => typeof c.activeProductCount === 'number'));

    const allDistRes = await request(app)
      .get('/api/v1/districts')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(allDistRes.status, 200);
    assert.equal(allDistRes.body.data.length, 11);
    assert.deepEqual(
      allDistRes.body.data.map((d) => d.name),
      [...PADANG_DISTRICTS]
    );

    const activeDistRes = await request(app)
      .get('/api/v1/districts?onlyWithProducts=true')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(activeDistRes.status, 200);
    assert.ok(activeDistRes.body.data.length >= 1);
    assert.ok(activeDistRes.body.data.every((d) => d.activeProductCount > 0));
  });

  it('4. verifies /products search, wildcard escaping, combined filters, OUT_OF_STOCK visibility, and /products/:id', async () => {
    // Full catalog (all 6 seeded products including OUT_OF_STOCK)
    const allRes = await request(app)
      .get('/api/v1/products?page=1&limit=20')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(allRes.status, 200);
    assert.equal(allRes.body.data.length, 6);
    assert.equal(allRes.body.meta.total, 6);
    assert.equal(allRes.body.meta.totalPages, 1);

    const outOfStockItem = allRes.body.data.find((p) => p.availabilityStatus === 'OUT_OF_STOCK');
    assert.ok(outOfStockItem, 'OUT_OF_STOCK product must remain visible in catalog');
    assert.equal(typeof outOfStockItem.price, 'number');
    assert.equal(Number.isInteger(outOfStockItem.price), true);
    assert.ok(!Number.isNaN(Date.parse(outOfStockItem.availabilityUpdatedAt)));

    // Case-insensitive merchant search with surrounding whitespace
    const uniRaniRes = await request(app)
      .get('/api/v1/products?search=%20%20UNI%20RANI%20%20')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(uniRaniRes.status, 200);
    assert.equal(uniRaniRes.body.data.length, 2);

    // Product name search
    const browniesRes = await request(app)
      .get('/api/v1/products?search=brownies')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(browniesRes.status, 200);
    assert.equal(browniesRes.body.data.length, 1);
    const browniesId = browniesRes.body.data[0].id;

    // Product detail
    const detailRes = await request(app)
      .get(`/api/v1/products/${browniesId}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(detailRes.status, 200);
    assert.equal(detailRes.body.data.id, browniesId);
    assert.equal(detailRes.body.data.price, 45000);
    assert.ok('logoUrl' in detailRes.body.data.merchant);

    // Combined filter: Padang Barat + Minuman -> Kopi Susu Gula Aren Minang
    const cats = (
      await request(app).get('/api/v1/categories').set('Authorization', `Bearer ${adminToken}`)
    ).body.data;
    const minumanCat = cats.find((c) => c.name === 'Minuman');
    assert.ok(minumanCat);

    const combinedRes = await request(app)
      .get(`/api/v1/products?district=Padang%20Barat&categoryId=${minumanCat.id}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(combinedRes.status, 200);
    assert.equal(combinedRes.body.data.length, 1);
    assert.match(combinedRes.body.data[0].name, /Kopi Susu/i);

    // Empty combined filter (Pauh + Minuman) -> 200 empty array
    const emptyCombined = await request(app)
      .get(`/api/v1/products?district=Pauh&categoryId=${minumanCat.id}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(emptyCombined.status, 200);
    assert.deepEqual(emptyCombined.body.data, []);
    assert.equal(emptyCombined.body.meta.total, 0);
    assert.equal(emptyCombined.body.meta.totalPages, 0);

    // LIKE wildcard & SQL injection safety (% must be escaped literally, not match all rows)
    const wildcardRes = await request(app)
      .get('/api/v1/products?search=%25')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(wildcardRes.status, 200);
    assert.deepEqual(wildcardRes.body.data, []);

    const sqliRes = await request(app)
      .get(`/api/v1/products?search=${encodeURIComponent("' OR '1'='1")}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(sqliRes.status, 200);
    assert.deepEqual(sqliRes.body.data, []);

    // Missing product UUID -> 404
    const missingDetail = await request(app)
      .get('/api/v1/products/99999999-9999-4999-8999-999999999999')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(missingDetail.status, 404);
    assert.equal(missingDetail.body.error.code, 'NOT_FOUND');
  });

  it('5. excludes inactive products, products of inactive UMKM, and products of inactive categories from customer discovery', async () => {
    const suffix = crypto.randomBytes(4).toString('hex');

    // Create an isolated synthetic active category, UMKM, and product
    const { client } = await createDbClient({ role: 'migration' });
    let syntheticCategoryId;
    try {
      const catInsert = await client.query(
        `INSERT INTO public.categories (name, is_active) VALUES ($1, TRUE) RETURNING id`,
        [`Kategori Uji 5B ${suffix}`]
      );
      syntheticCategoryId = catInsert.rows[0].id;
      createdCategoryIds.push(syntheticCategoryId);
    } finally {
      await client.end().catch(() => {});
    }

    const umkmRes = await request(app)
      .post('/api/v1/admin/umkm')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: `UMKM Uji 5B ${suffix}`,
        story: 'UMKM sintetis untuk uji eksklusi nonaktif.',
        district: 'Nanggalo',
        address: 'Jl. Nanggalo Uji No. 5B, Padang',
        whatsappNumber: '6281200005522',
      });
    assert.equal(umkmRes.status, 201);
    const umkmId = umkmRes.body.data.id;
    createdUmkmIds.push(umkmId);

    const prodRes = await request(app)
      .post('/api/v1/admin/products')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        umkmId,
        categoryId: syntheticCategoryId,
        name: `Produk Uji 5B ${suffix}`,
        description: 'Produk sintetis untuk uji eksklusi nonaktif.',
        price: 18000,
        unit: 'pcs',
      });
    assert.equal(prodRes.status, 201);
    const productId = prodRes.body.data.id;
    createdProductIds.push(productId);

    // Initially discoverable
    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      200
    );

    // 1) Deactivate product -> excluded
    await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });
    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );

    // Reactivate product
    await request(app)
      .patch(`/api/v1/admin/products/${productId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: true });
    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      200
    );

    // 2) Deactivate UMKM -> product excluded even though product.is_active=TRUE
    await request(app)
      .patch(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });
    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
    const searchAfterUmkmDeact = await request(app)
      .get(`/api/v1/products?search=${encodeURIComponent(suffix)}`)
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(searchAfterUmkmDeact.body.data.length, 0);

    // Reactivate UMKM -> product becomes visible again
    await request(app)
      .patch(`/api/v1/admin/umkm/${umkmId}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: true });
    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      200
    );

    // 3) Deactivate category -> product & category excluded from discovery
    const { client: catClient } = await createDbClient({ role: 'migration' });
    try {
      await catClient.query('UPDATE public.categories SET is_active = FALSE WHERE id = $1', [
        syntheticCategoryId,
      ]);
    } finally {
      await catClient.end().catch(() => {});
    }

    assert.equal(
      (await request(app).get(`/api/v1/products/${productId}`).set('Authorization', `Bearer ${adminToken}`)).status,
      404
    );
    const catsAfter = await request(app)
      .get('/api/v1/categories')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.ok(!catsAfter.body.data.some((c) => c.id === syntheticCategoryId));
  });
});
