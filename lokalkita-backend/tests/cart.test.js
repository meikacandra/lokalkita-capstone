import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { after, before, describe, it } from 'node:test';
import jwt from 'jsonwebtoken';
import request from 'supertest';
import { createDbClient } from '../database/config/db_client.js';
import { createApp } from '../src/app.js';
import { closeDatabasePool, createDatabasePool } from '../src/config/database.js';
import { loadRuntimeEnv } from '../src/config/env.js';
import { signAccessToken } from '../src/utils/jwt.js';

const MOCK_JWT_CONFIG = Object.freeze({
  secret: 'unit-test-secret-for-lokalkita-phase-6-cart-validation-tests-64b',
  expiresIn: '24h',
  expiresInSeconds: 86400,
  issuer: 'lokalkita-api',
  audience: 'lokalkita-clients',
});

const MOCK_CUSTOMER_ID = '10000000-0000-4000-8000-000000000061';
const MOCK_INACTIVE_CUSTOMER_ID = '10000000-0000-4000-8000-000000000062';
const MOCK_ADMIN_ID = '10000000-0000-4000-8000-000000000063';
const MOCK_MERCHANT_A = '20000000-0000-4000-8000-000000000061';
const MOCK_MERCHANT_B = '20000000-0000-4000-8000-000000000062';
const MOCK_PROD_1 = '30000000-0000-4000-8000-000000000061';
const MOCK_PROD_2 = '30000000-0000-4000-8000-000000000062';
const MOCK_PROD_3 = '30000000-0000-4000-8000-000000000063';
const MOCK_PROD_OOS = '30000000-0000-4000-8000-000000000064';
const MOCK_PROD_OTHER_UMKM = '30000000-0000-4000-8000-000000000065';
const MOCK_PROD_INACTIVE = '30000000-0000-4000-8000-000000000066';
const MOCK_PROD_INACTIVE_CAT = '30000000-0000-4000-8000-000000000067';

function createMockCartApp(snapshotHandler) {
  const users = new Map([
    [
      MOCK_CUSTOMER_ID,
      {
        id: MOCK_CUSTOMER_ID,
        full_name: 'Konsumen Uji Cart',
        email: 'cart.customer@example.com',
        role: 'CUSTOMER',
        is_active: true,
        created_at: new Date('2026-12-01T00:00:00.000Z'),
      },
    ],
    [
      MOCK_INACTIVE_CUSTOMER_ID,
      {
        id: MOCK_INACTIVE_CUSTOMER_ID,
        full_name: 'Konsumen Nonaktif',
        email: 'inactive.customer@example.com',
        role: 'CUSTOMER',
        is_active: false,
        created_at: new Date('2026-12-01T00:00:00.000Z'),
      },
    ],
    [
      MOCK_ADMIN_ID,
      {
        id: MOCK_ADMIN_ID,
        full_name: 'Admin Uji Cart',
        email: 'cart.admin@example.com',
        role: 'ADMIN',
        is_active: true,
        created_at: new Date('2026-12-01T00:00:00.000Z'),
      },
    ],
  ]);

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
    findUserById: async (id) => users.get(id) || null,
    cartStore: {
      fetchCartSnapshot: snapshotHandler,
    },
    rateLimitConfig: { windowMs: 60000, max: 1000 },
  });

  const customerToken = signAccessToken(
    { userId: MOCK_CUSTOMER_ID, role: 'CUSTOMER' },
    MOCK_JWT_CONFIG
  ).accessToken;
  const inactiveCustomerToken = signAccessToken(
    { userId: MOCK_INACTIVE_CUSTOMER_ID, role: 'CUSTOMER' },
    MOCK_JWT_CONFIG
  ).accessToken;
  const adminToken = signAccessToken(
    { userId: MOCK_ADMIN_ID, role: 'ADMIN' },
    MOCK_JWT_CONFIG
  ).accessToken;
  const expiredToken = jwt.sign({ role: 'CUSTOMER' }, MOCK_JWT_CONFIG.secret, {
    algorithm: 'HS256',
    subject: MOCK_CUSTOMER_ID,
    issuer: MOCK_JWT_CONFIG.issuer,
    audience: MOCK_JWT_CONFIG.audience,
    expiresIn: -30,
  });

  return { app, customerToken, inactiveCustomerToken, adminToken, expiredToken };
}

function makeDefaultSnapshot() {
  return {
    merchant: {
      id: MOCK_MERCHANT_A,
      name: 'Dapur Uni Rani',
      district: 'Pauh',
      whatsapp_number: '6281200000001',
      is_active: true,
    },
    products: [
      {
        id: MOCK_PROD_1,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Brownies Cokelat Panggang',
        price: 45000,
        unit: 'kotak',
        availability_status: 'READY_STOCK',
        availability_updated_at: new Date('2026-12-07T01:00:00.000Z'),
        is_active: true,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_2,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Bolu Pisang Raja Lembut',
        price: 35000,
        unit: 'kotak',
        availability_status: 'LIMITED_STOCK',
        availability_updated_at: new Date('2026-12-07T02:15:00.000Z'),
        is_active: true,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_3,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Totebag Tenun Songket',
        price: 65000,
        unit: 'pcs',
        availability_status: 'PRE_ORDER',
        availability_updated_at: new Date('2026-12-07T00:30:00.000Z'),
        is_active: true,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_OOS,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Keripik Habis',
        price: 28000,
        unit: 'bungkus',
        availability_status: 'OUT_OF_STOCK',
        availability_updated_at: new Date('2026-12-07T04:00:00.000Z'),
        is_active: true,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_OTHER_UMKM,
        umkm_id: MOCK_MERCHANT_B,
        name: 'Kopi UMKM Lain',
        price: 22000,
        unit: 'botol',
        availability_status: 'READY_STOCK',
        availability_updated_at: new Date('2026-12-07T03:00:00.000Z'),
        is_active: true,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_INACTIVE,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Produk Nonaktif',
        price: 20000,
        unit: 'pcs',
        availability_status: 'READY_STOCK',
        availability_updated_at: new Date('2026-12-07T03:00:00.000Z'),
        is_active: false,
        category_is_active: true,
      },
      {
        id: MOCK_PROD_INACTIVE_CAT,
        umkm_id: MOCK_MERCHANT_A,
        name: 'Produk Kategori Nonaktif',
        price: 20000,
        unit: 'pcs',
        availability_status: 'READY_STOCK',
        availability_updated_at: new Date('2026-12-07T03:00:00.000Z'),
        is_active: true,
        category_is_active: false,
      },
    ],
  };
}

describe('Phase 6 Cart Validation — Auth, RBAC & Request Validation (Mocked Tests)', () => {
  it('1. enforces CUSTOMER-only JWT auth (401 missing/invalid/expired/inactive, 403 ADMIN, 200 CUSTOMER)', async () => {
    const { app, customerToken, inactiveCustomerToken, adminToken, expiredToken } =
      createMockCartApp(async () => makeDefaultSnapshot());

    const payload = {
      merchantId: MOCK_MERCHANT_A,
      items: [{ productId: MOCK_PROD_1, quantity: 2, displayedUnitPrice: 45000 }],
    };

    assert.equal((await request(app).post('/api/v1/cart/validate').send(payload)).status, 401);
    assert.equal(
      (await request(app).post('/api/v1/cart/validate').set('Authorization', 'Bearer bad.jwt').send(payload)).status,
      401
    );

    const expRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${expiredToken}`)
      .send(payload);
    assert.equal(expRes.status, 401);
    assert.equal(expRes.body.error.code, 'TOKEN_EXPIRED');

    const inactRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${inactiveCustomerToken}`)
      .send(payload);
    assert.equal(inactRes.status, 401);
    assert.equal(inactRes.body.error.code, 'ACCOUNT_INACTIVE');

    const adminRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${adminToken}`)
      .send(payload);
    assert.equal(adminRes.status, 403);
    assert.equal(adminRes.body.error.code, 'FORBIDDEN');

    const okRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send(payload);
    assert.equal(okRes.status, 200);
    assert.equal(okRes.body.data.merchantSubtotal, 90000);
  });

  it('2. rejects EMPTY_CART, DUPLICATE_PRODUCT, INVALID_QUANTITY, invalid UUIDs/prices, >50 items, and unknown/client-total fields', async () => {
    const { app, customerToken } = createMockCartApp(async () => makeDefaultSnapshot());
    const post = (body) =>
      request(app)
        .post('/api/v1/cart/validate')
        .set('Authorization', `Bearer ${customerToken}`)
        .send(body);

    // EMPTY_CART
    const emptyRes = await post({ merchantId: MOCK_MERCHANT_A, items: [] });
    assert.equal(emptyRes.status, 400);
    assert.equal(emptyRes.body.error.code, 'EMPTY_CART');

    // DUPLICATE_PRODUCT (case-insensitive)
    const dupRes = await post({
      merchantId: MOCK_MERCHANT_A,
      items: [
        { productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000 },
        { productId: MOCK_PROD_1.toUpperCase(), quantity: 2, displayedUnitPrice: 45000 },
      ],
    });
    assert.equal(dupRes.status, 400);
    assert.equal(dupRes.body.error.code, 'DUPLICATE_PRODUCT');

    // INVALID_QUANTITY (0, negative, float, 100, string)
    for (const badQty of [0, -1, 1.5, 100, '2']) {
      const qtyRes = await post({
        merchantId: MOCK_MERCHANT_A,
        items: [{ productId: MOCK_PROD_1, quantity: badQty, displayedUnitPrice: 45000 }],
      });
      assert.equal(qtyRes.status, 400);
      assert.equal(qtyRes.body.error.code, 'INVALID_QUANTITY');
    }

    // Invalid merchantId & productId UUIDs
    assert.equal(
      (await post({ merchantId: 'bad-uuid', items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000 }] })).status,
      400
    );
    assert.equal(
      (await post({ merchantId: MOCK_MERCHANT_A, items: [{ productId: 'bad-uuid', quantity: 1, displayedUnitPrice: 45000 }] })).status,
      400
    );

    // Invalid displayedUnitPrice (0, negative, float, string, > 100M)
    for (const badPrice of [0, -100, 45000.5, '45000', 100000001]) {
      assert.equal(
        (await post({ merchantId: MOCK_MERCHANT_A, items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: badPrice }] })).status,
        400
      );
    }

    // Unknown/protected fields (client-supplied total or role)
    assert.equal(
      (await post({
        merchantId: MOCK_MERCHANT_A,
        merchantSubtotal: 1000,
        items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000 }],
      })).status,
      400
    );
    assert.equal(
      (await post({
        merchantId: MOCK_MERCHANT_A,
        items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000, lineSubtotal: 1 }],
      })).status,
      400
    );

    // > 50 distinct items rejected
    const fiftyOneItems = Array.from({ length: 51 }, (_, i) => ({
      productId: `30000000-0000-4000-8000-${String(i + 1).padStart(12, '0')}`,
      quantity: 1,
      displayedUnitPrice: 10000,
    }));
    const tooManyRes = await post({ merchantId: MOCK_MERCHANT_A, items: fiftyOneItems });
    assert.equal(tooManyRes.status, 400);
    assert.equal(tooManyRes.body.error.code, 'VALIDATION_ERROR');
  });
});

describe('Phase 6 Cart Validation — Merchant, Product, Price & Safe Arithmetic Rules (Mocked Store)', () => {
  it('3. validates merchant missing/inactive (409 MERCHANT_UNAVAILABLE) and malformed persisted contact (409 INVALID_MERCHANT_CONTACT)', async () => {
    const validReq = {
      merchantId: MOCK_MERCHANT_A,
      items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000 }],
    };

    // Missing merchant
    const m1 = createMockCartApp(async () => ({ merchant: null, products: [] }));
    const r1 = await request(m1.app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${m1.customerToken}`)
      .send(validReq);
    assert.equal(r1.status, 409);
    assert.equal(r1.body.error.code, 'MERCHANT_UNAVAILABLE');

    // Inactive merchant
    const m2 = createMockCartApp(async () => ({
      merchant: { ...makeDefaultSnapshot().merchant, is_active: false },
      products: makeDefaultSnapshot().products,
    }));
    const r2 = await request(m2.app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${m2.customerToken}`)
      .send(validReq);
    assert.equal(r2.status, 409);
    assert.equal(r2.body.error.code, 'MERCHANT_UNAVAILABLE');

    // Malformed persisted WhatsApp contact (impossible in DB due to CHECK constraint, mocked safely here)
    const m3 = createMockCartApp(async () => ({
      merchant: { ...makeDefaultSnapshot().merchant, whatsapp_number: '+62 812-invalid' },
      products: makeDefaultSnapshot().products,
    }));
    const r3 = await request(m3.app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${m3.customerToken}`)
      .send(validReq);
    assert.equal(r3.status, 409);
    assert.equal(r3.body.error.code, 'INVALID_MERCHANT_CONTACT');
  });

  it('4. validates availability (READY/LIMITED/PRE_ORDER ok, OUT_OF_STOCK/inactive/missing rejected) and ownership mismatch precedence', async () => {
    const { app, customerToken } = createMockCartApp(async () => makeDefaultSnapshot());
    const post = (items) =>
      request(app)
        .post('/api/v1/cart/validate')
        .set('Authorization', `Bearer ${customerToken}`)
        .send({ merchantId: MOCK_MERCHANT_A, items });

    // READY_STOCK + LIMITED_STOCK + PRE_ORDER all eligible -> 200
    const allEligible = await post([
      { productId: MOCK_PROD_1, quantity: 2, displayedUnitPrice: 45000 },
      { productId: MOCK_PROD_2, quantity: 1, displayedUnitPrice: 35000 },
      { productId: MOCK_PROD_3, quantity: 1, displayedUnitPrice: 65000 },
    ]);
    assert.equal(allEligible.status, 200);
    assert.equal(allEligible.body.data.merchantSubtotal, 190000);
    assert.equal(allEligible.body.data.items.length, 3);
    assert.equal(allEligible.body.data.orderId, undefined);
    assert.equal(allEligible.body.data.paymentId, undefined);

    // OUT_OF_STOCK -> 409 PRODUCT_UNAVAILABLE
    const oosRes = await post([
      { productId: MOCK_PROD_OOS, quantity: 1, displayedUnitPrice: 28000 },
    ]);
    assert.equal(oosRes.status, 409);
    assert.equal(oosRes.body.error.code, 'PRODUCT_UNAVAILABLE');
    assert.equal(oosRes.body.error.details[0].availabilityStatus, 'OUT_OF_STOCK');

    // Missing product, inactive product, inactive category -> 409 PRODUCT_UNAVAILABLE
    for (const prodId of [
      '30000000-0000-4000-8000-000000000999',
      MOCK_PROD_INACTIVE,
      MOCK_PROD_INACTIVE_CAT,
    ]) {
      const res = await post([{ productId: prodId, quantity: 1, displayedUnitPrice: 20000 }]);
      assert.equal(res.status, 409);
      assert.equal(res.body.error.code, 'PRODUCT_UNAVAILABLE');
    }

    // Precedence: cross-merchant mismatch + unavailable + price changed -> top-level PRODUCT_MERCHANT_MISMATCH
    const mismatchRes = await post([
      { productId: MOCK_PROD_OTHER_UMKM, quantity: 1, displayedUnitPrice: 10000 },
      { productId: MOCK_PROD_OOS, quantity: 1, displayedUnitPrice: 28000 },
    ]);
    assert.equal(mismatchRes.status, 409);
    assert.equal(mismatchRes.body.error.code, 'PRODUCT_MERCHANT_MISMATCH');
    assert.equal(mismatchRes.body.error.details.length, 2);
  });

  it('5. detects PRICE_CHANGED with updatedSummary, supports revalidation, detects subsequent change, and verifies max safe integer arithmetic', async () => {
    let currentBrowniesPrice = 48000;
    const { app, customerToken } = createMockCartApp(async () => {
      const snap = makeDefaultSnapshot();
      snap.products[0].price = currentBrowniesPrice;
      return snap;
    });

    const post = (items) =>
      request(app)
        .post('/api/v1/cart/validate')
        .set('Authorization', `Bearer ${customerToken}`)
        .send({ merchantId: MOCK_MERCHANT_A, items });

    // Stale displayed price 45000 vs DB 48000 -> 409 PRICE_CHANGED
    const changed1 = await post([
      { productId: MOCK_PROD_1, quantity: 2, displayedUnitPrice: 45000 },
      { productId: MOCK_PROD_2, quantity: 1, displayedUnitPrice: 35000 },
    ]);
    assert.equal(changed1.status, 409);
    assert.equal(changed1.body.error.code, 'PRICE_CHANGED');
    assert.equal(changed1.body.error.details.length, 1);
    assert.equal(changed1.body.error.details[0].displayedUnitPrice, 45000);
    assert.equal(changed1.body.error.details[0].currentUnitPrice, 48000);
    assert.equal(changed1.body.error.details[0].updatedLineSubtotal, 96000);
    assert.deepEqual(changed1.body.error.updatedSummary, {
      merchantId: MOCK_MERCHANT_A,
      merchantSubtotal: 131000,
    });

    // Customer confirms updated price 48000 -> 200 OK
    const revalOk = await post([
      { productId: MOCK_PROD_1, quantity: 2, displayedUnitPrice: 48000 },
      { productId: MOCK_PROD_2, quantity: 1, displayedUnitPrice: 35000 },
    ]);
    assert.equal(revalOk.status, 200);
    assert.equal(revalOk.body.data.merchantSubtotal, 131000);

    // Subsequent price change to 50000 -> 409 PRICE_CHANGED again
    currentBrowniesPrice = 50000;
    const changed2 = await post([
      { productId: MOCK_PROD_1, quantity: 2, displayedUnitPrice: 48000 },
      { productId: MOCK_PROD_2, quantity: 1, displayedUnitPrice: 35000 },
    ]);
    assert.equal(changed2.status, 409);
    assert.equal(changed2.body.error.code, 'PRICE_CHANGED');
    assert.equal(changed2.body.error.updatedSummary.merchantSubtotal, 135000);

    // Max permitted arithmetic: 50 items * 99 qty * Rp100,000,000 = 495,000,000,000 (safe integer)
    const maxProducts = Array.from({ length: 50 }, (_, i) => ({
      id: `30000000-0000-4000-8000-${String(i + 1).padStart(12, '0')}`,
      umkm_id: MOCK_MERCHANT_A,
      name: `Max Product ${i + 1}`,
      price: 100000000,
      unit: 'pcs',
      availability_status: 'READY_STOCK',
      availability_updated_at: new Date('2026-12-07T01:00:00.000Z'),
      is_active: true,
      category_is_active: true,
    }));
    const maxApp = createMockCartApp(async () => ({
      merchant: makeDefaultSnapshot().merchant,
      products: maxProducts,
    }));
    const maxRes = await request(maxApp.app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${maxApp.customerToken}`)
      .send({
        merchantId: MOCK_MERCHANT_A,
        items: maxProducts.map((p) => ({
          productId: p.id,
          quantity: 99,
          displayedUnitPrice: 100000000,
        })),
      });
    assert.equal(maxRes.status, 200);
    assert.equal(maxRes.body.data.merchantSubtotal, 495000000000);
    assert.equal(Number.isSafeInteger(maxRes.body.data.merchantSubtotal), true);
  });

  it('6. returns sanitized 500 INTERNAL_ERROR on unexpected database failure without leaking internals', async () => {
    const { app, customerToken } = createMockCartApp(async () => {
      throw new Error('SELECT * FROM public.umkm failed on postgresql://user:secret@host/db');
    });
    const res = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send({
        merchantId: MOCK_MERCHANT_A,
        items: [{ productId: MOCK_PROD_1, quantity: 1, displayedUnitPrice: 45000 }],
      });
    assert.equal(res.status, 500);
    assert.equal(res.body.error.code, 'INTERNAL_ERROR');
    assert.ok(!JSON.stringify(res.body).includes('postgresql://'));
    assert.ok(!JSON.stringify(res.body).includes('SELECT'));
  });
});

describe('Phase 6 Cart Validation — Live PostgreSQL Integration (Supabase lokalkita_app)', () => {
  let pool;
  let app;
  let customerToken;
  let createdCustomerId;
  let customerEmail;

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

    const suffix = crypto.randomBytes(5).toString('hex');
    customerEmail = `phase6.cart.int.${suffix}@example.com`;
    const password = `CartTest6!${suffix}`;

    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Konsumen Integrasi Cart',
      email: customerEmail,
      password,
    });
    assert.equal(regRes.status, 201);
    createdCustomerId = regRes.body.data.user.id;

    const loginRes = await request(app).post('/api/v1/auth/login').send({
      email: customerEmail,
      password,
    });
    assert.equal(loginRes.status, 200);
    customerToken = loginRes.body.data.accessToken;
  });

  after(async () => {
    if (createdCustomerId) {
      const { client } = await createDbClient({ role: 'migration' });
      try {
        await client.query(
          `DELETE FROM public.users WHERE id = $1 AND email = $2 AND role = 'CUSTOMER'`,
          [createdCustomerId, customerEmail]
        );
      } finally {
        await client.end().catch(() => {});
      }
    }
    if (pool) {
      await closeDatabasePool(pool);
    }
  });

  it('7. validates seeded multi-item cart (Rp125.000), detects PRICE_CHANGED, OUT_OF_STOCK, and cross-merchant mismatch read-only', async () => {
    // Discover seeded products via real API
    const prodRes = await request(app)
      .get('/api/v1/products?limit=20')
      .set('Authorization', `Bearer ${customerToken}`);
    assert.equal(prodRes.status, 200);

    const brownies = prodRes.body.data.find((p) => /Brownies/i.test(p.name));
    const bolu = prodRes.body.data.find((p) => /Bolu Pisang/i.test(p.name));
    const kopi = prodRes.body.data.find((p) => /Kopi Susu/i.test(p.name));
    const sanjai = prodRes.body.data.find((p) => p.availabilityStatus === 'OUT_OF_STOCK');
    assert.ok(brownies && bolu && kopi && sanjai);

    // 1) Valid 2 Brownies (45000) + 1 Bolu (35000) = 125000
    const okRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send({
        merchantId: brownies.merchant.id,
        items: [
          { productId: brownies.id, quantity: 2, displayedUnitPrice: brownies.price },
          { productId: bolu.id, quantity: 1, displayedUnitPrice: bolu.price },
        ],
      });
    assert.equal(okRes.status, 200);
    assert.equal(okRes.body.success, true);
    assert.equal(okRes.body.data.merchant.id, brownies.merchant.id);
    assert.equal(okRes.body.data.merchant.name, 'Dapur Uni Rani');
    assert.match(okRes.body.data.merchant.whatsappNumber, /^62[0-9]{8,13}$/);
    assert.equal(okRes.body.data.merchantSubtotal, 125000);
    assert.equal(okRes.body.data.items[0].lineSubtotal, 90000);
    assert.equal(okRes.body.data.items[1].lineSubtotal, 35000);
    assert.ok(!Number.isNaN(Date.parse(okRes.body.data.validatedAt)));

    // 2) Stale displayed price -> 409 PRICE_CHANGED
    const priceChangedRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send({
        merchantId: brownies.merchant.id,
        items: [
          { productId: brownies.id, quantity: 2, displayedUnitPrice: 40000 },
          { productId: bolu.id, quantity: 1, displayedUnitPrice: bolu.price },
        ],
      });
    assert.equal(priceChangedRes.status, 409);
    assert.equal(priceChangedRes.body.error.code, 'PRICE_CHANGED');
    assert.equal(priceChangedRes.body.error.updatedSummary.merchantSubtotal, 125000);

    // 3) OUT_OF_STOCK product -> 409 PRODUCT_UNAVAILABLE
    const oosRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send({
        merchantId: sanjai.merchant.id,
        items: [{ productId: sanjai.id, quantity: 1, displayedUnitPrice: sanjai.price }],
      });
    assert.equal(oosRes.status, 409);
    assert.equal(oosRes.body.error.code, 'PRODUCT_UNAVAILABLE');

    // 4) Cross-merchant mismatch -> 409 PRODUCT_MERCHANT_MISMATCH
    const mismatchRes = await request(app)
      .post('/api/v1/cart/validate')
      .set('Authorization', `Bearer ${customerToken}`)
      .send({
        merchantId: brownies.merchant.id,
        items: [{ productId: kopi.id, quantity: 1, displayedUnitPrice: kopi.price }],
      });
    assert.equal(mismatchRes.status, 409);
    assert.equal(mismatchRes.body.error.code, 'PRODUCT_MERCHANT_MISMATCH');
  });
});
