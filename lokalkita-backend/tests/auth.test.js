import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { validateJwtSecret } from '../src/config/env.js';
import { authorizeRoles } from '../src/middlewares/authorize.js';
import { parseExpiresInToSeconds, signAccessToken } from '../src/utils/jwt.js';

const TEST_JWT_CONFIG = Object.freeze({
  secret: crypto.randomBytes(32).toString('hex'),
  expiresIn: '24h',
  expiresInSeconds: 86400,
  issuer: 'lokalkita-api',
  audience: 'lokalkita-clients',
});

const TEST_BCRYPT_ROUNDS = 10;

/**
 * Deterministic in-memory user store mirroring PostgreSQL users table constraints
 * (unique normalized email, UUID PK, active flag, role).
 */
function createInMemoryUserStore(initialUsers = []) {
  const byId = new Map();
  const byEmail = new Map();

  for (const user of initialUsers) {
    byId.set(user.id, { ...user });
    byEmail.set(user.email, byId.get(user.id));
  }

  return {
    byId,
    byEmail,
    async createCustomer({ fullName, email, passwordHash }) {
      if (byEmail.has(email)) {
        const err = new Error('duplicate key value violates unique constraint "uq_users_email"');
        err.code = '23505';
        throw err;
      }
      const row = {
        id: crypto.randomUUID(),
        full_name: fullName,
        email,
        password_hash: passwordHash,
        role: 'CUSTOMER',
        is_active: true,
        created_at: new Date(),
      };
      byId.set(row.id, row);
      byEmail.set(email, row);
      return row;
    },
    async findByEmail(email) {
      return byEmail.get(email) || null;
    },
    async findById(id) {
      return byId.get(id) || null;
    },
  };
}

function buildAuthTestApp({
  store,
  authRateLimitMax = 50,
  jwtConfig = TEST_JWT_CONFIG,
  findUserByIdOverride = null,
} = {}) {
  return createApp({
    corsOrigins: ['http://localhost:5173'],
    rateLimitConfig: { windowMs: 60_000, max: 500 },
    authRateLimitConfig: { windowMs: 60_000, max: authRateLimitMax },
    checkReadiness: async () => true,
    jwtConfig,
    bcryptRounds: TEST_BCRYPT_ROUNDS,
    authUserStore: store,
    findUserById: findUserByIdOverride || ((id) => store.findById(id)),
    mountTestRoutes(app, { authenticateMiddleware, authorizeRoles: rbac }) {
      app.get(
        '/api/v1/_test/customer-only',
        authenticateMiddleware,
        rbac('CUSTOMER'),
        (req, res) => res.json({ success: true, data: { role: req.user.role } })
      );
      app.get(
        '/api/v1/_test/admin-only',
        authenticateMiddleware,
        rbac('ADMIN'),
        (req, res) => res.json({ success: true, data: { role: req.user.role } })
      );
    },
  });
}

describe('Phase 4 Configuration & Utility Checks (Unit Tests)', () => {
  it('1. validateJwtSecret rejects empty, placeholder, weak, and <256-bit secrets', () => {
    assert.throws(() => validateJwtSecret(''), /belum dikonfigurasi/i);
    assert.throws(() => validateJwtSecret('replace-with-strong-secret'), /belum dikonfigurasi/i);
    assert.throws(() => validateJwtSecret('secret'), /lemah/i);
    assert.throws(() => validateJwtSecret('short-secret-under-32-bytes'), /minimal 32 byte/i);
    assert.equal(validateJwtSecret(TEST_JWT_CONFIG.secret), TEST_JWT_CONFIG.secret);
  });

  it('2. parseExpiresInToSeconds validates duration formats accurately', () => {
    assert.equal(parseExpiresInToSeconds('24h'), 86400);
    assert.equal(parseExpiresInToSeconds('30m'), 1800);
    assert.equal(parseExpiresInToSeconds('3600s'), 3600);
    assert.equal(parseExpiresInToSeconds('7d'), 7 * 86400);
    assert.throws(() => parseExpiresInToSeconds('invalid'));
    assert.throws(() => parseExpiresInToSeconds('0h'));
  });

  it('3. authorizeRoles rejects non-MVP roles such as SELLER or SUPER_ADMIN', () => {
    assert.throws(() => authorizeRoles('SELLER'), /Role tidak valid/i);
    assert.throws(() => authorizeRoles('SUPER_ADMIN'), /Role tidak valid/i);
    assert.throws(() => authorizeRoles(), /minimal satu role/i);
  });
});

describe('Phase 4 Registration (POST /api/v1/auth/register — Mocked Store)', () => {
  it('4. registers a customer, normalizes email, hashes password with bcrypt, assigns CUSTOMER, and omits token & hash', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({ store });

    const rawPassword = '  PassWithSpaces123!  ';
    const res = await request(app).post('/api/v1/auth/register').send({
      fullName: '  Nadia Putri  ',
      email: '  Nadia.Putri@Unand.AC.ID  ',
      password: rawPassword,
    });

    assert.equal(res.status, 201);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.user.fullName, 'Nadia Putri');
    assert.equal(res.body.data.user.email, 'nadia.putri@unand.ac.id');
    assert.equal(res.body.data.user.role, 'CUSTOMER');
    assert.equal(res.body.data.accessToken, undefined);
    assert.equal(res.body.data.user.passwordHash, undefined);
    assert.equal(res.body.data.user.password_hash, undefined);

    const stored = await store.findByEmail('nadia.putri@unand.ac.id');
    assert.ok(stored);
    assert.notEqual(stored.password_hash, rawPassword);
    assert.equal(stored.password_hash.startsWith('$2b$'), true);
    // Confirm password was NOT trimmed or modified before hashing
    assert.equal(await bcrypt.compare(rawPassword, stored.password_hash), true);
    assert.equal(await bcrypt.compare(rawPassword.trim(), stored.password_hash), false);
  });

  it('5. rejects duplicate normalized email with 409 EMAIL_ALREADY_EXISTS', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({ store });

    const first = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Nadia Putri',
      email: 'nadia@unand.ac.id',
      password: 'Password123',
    });
    assert.equal(first.status, 201);

    const dup = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Nadia Lain',
      email: '  NADIA@UNAND.AC.ID ',
      password: 'Password456',
    });
    assert.equal(dup.status, 409);
    assert.equal(dup.body.success, false);
    assert.equal(dup.body.error.code, 'EMAIL_ALREADY_EXISTS');
  });

  it('6. handles concurrent duplicate registrations safely via DB unique constraint 23505', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({ store });

    const [r1, r2] = await Promise.all([
      request(app).post('/api/v1/auth/register').send({
        fullName: 'Race User 1',
        email: 'race@unand.ac.id',
        password: 'Password123',
      }),
      request(app).post('/api/v1/auth/register').send({
        fullName: 'Race User 2',
        email: 'RACE@unand.ac.id',
        password: 'Password123',
      }),
    ]);

    const statuses = [r1.status, r2.status].sort();
    assert.deepEqual(statuses, [201, 409]);
  });

  it('7. rejects missing fields, invalid email, short fullName, weak password, and >72 UTF-8 byte password', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({ store });

    // Missing required fields
    const missingRes = await request(app).post('/api/v1/auth/register').send({});
    assert.equal(missingRes.status, 400);
    assert.equal(missingRes.body.error.code, 'VALIDATION_ERROR');

    // Invalid full name & email & short password
    const badRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'A',
      email: 'bukan-email',
      password: 'short',
    });
    assert.equal(badRes.status, 400);
    assert.equal(badRes.body.error.code, 'VALIDATION_ERROR');
    assert.ok(badRes.body.error.details.length >= 3);

    // Password > 72 UTF-8 bytes (multi-byte UTF-8 chars: 25 * 4 bytes = 100 bytes > 72)
    const longUtf8Password = '🔒'.repeat(25);
    const utf8Res = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Nadia Putri',
      email: 'utf8@unand.ac.id',
      password: longUtf8Password,
    });
    assert.equal(utf8Res.status, 400);
    assert.equal(utf8Res.body.error.code, 'VALIDATION_ERROR');
  });

  it('8. rejects ADMIN role injection with 403 ROLE_ASSIGNMENT_FORBIDDEN and unknown fields with 400', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({ store });

    const roleRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Hacker Admin',
      email: 'hacker@unand.ac.id',
      password: 'Password123',
      role: 'ADMIN',
    });
    assert.equal(roleRes.status, 403);
    assert.equal(roleRes.body.error.code, 'ROLE_ASSIGNMENT_FORBIDDEN');

    const unknownRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Extra Field',
      email: 'extra@unand.ac.id',
      password: 'Password123',
      isActive: true,
    });
    assert.equal(unknownRes.status, 400);
    assert.equal(unknownRes.body.error.code, 'VALIDATION_ERROR');
  });
});

describe('Phase 4 Login, JWT Middleware, RBAC, and /auth/me (Mocked Store)', () => {
  async function createSeededContext({ authRateLimitMax = 50 } = {}) {
    const customerHash = await bcrypt.hash('CustomerPass123', TEST_BCRYPT_ROUNDS);
    const adminHash = await bcrypt.hash('AdminPass123!', TEST_BCRYPT_ROUNDS);
    const inactiveHash = await bcrypt.hash('InactivePass123', TEST_BCRYPT_ROUNDS);

    const customerId = crypto.randomUUID();
    const adminId = crypto.randomUUID();
    const inactiveId = crypto.randomUUID();

    const store = createInMemoryUserStore([
      {
        id: customerId,
        full_name: 'Nadia Konsumen',
        email: 'nadia@unand.ac.id',
        password_hash: customerHash,
        role: 'CUSTOMER',
        is_active: true,
        created_at: new Date(),
      },
      {
        id: adminId,
        full_name: 'Admin Internal LokalKita',
        email: 'admin@lokalkita.id',
        password_hash: adminHash,
        role: 'ADMIN',
        is_active: true,
        created_at: new Date(),
      },
      {
        id: inactiveId,
        full_name: 'Akun Nonaktif',
        email: 'nonaktif@unand.ac.id',
        password_hash: inactiveHash,
        role: 'CUSTOMER',
        is_active: false,
        created_at: new Date(),
      },
    ]);

    const app = buildAuthTestApp({ store, authRateLimitMax });
    return { app, store, customerId, adminId, inactiveId };
  }

  it('9. logs in customer & admin with valid credentials, returns HS256 JWT (24h) and sanitized profile', async () => {
    const { app } = await createSeededContext();

    const custRes = await request(app).post('/api/v1/auth/login').send({
      email: '  NADIA@unand.ac.id ',
      password: 'CustomerPass123',
    });
    assert.equal(custRes.status, 200);
    assert.equal(custRes.body.success, true);
    assert.equal(custRes.body.data.tokenType, 'Bearer');
    assert.equal(custRes.body.data.expiresIn, 86400);
    assert.ok(custRes.body.data.accessToken);
    assert.equal(Number.isNaN(Date.parse(custRes.body.data.expiresAt)), false);
    assert.equal(custRes.body.data.user.role, 'CUSTOMER');
    assert.equal(custRes.body.data.user.password_hash, undefined);
    assert.equal(custRes.body.data.user.passwordHash, undefined);

    const adminRes = await request(app).post('/api/v1/auth/login').send({
      email: 'admin@lokalkita.id',
      password: 'AdminPass123!',
    });
    assert.equal(adminRes.status, 200);
    assert.equal(adminRes.body.data.user.role, 'ADMIN');
    assert.ok(adminRes.body.data.accessToken);
  });

  it('10. rejects wrong password and unknown account with identical generic 401 INVALID_CREDENTIALS', async () => {
    const { app } = await createSeededContext();

    const wrongPass = await request(app).post('/api/v1/auth/login').send({
      email: 'nadia@unand.ac.id',
      password: 'WrongPassword999',
    });
    const unknownUser = await request(app).post('/api/v1/auth/login').send({
      email: 'tidakada@unand.ac.id',
      password: 'WrongPassword999',
    });

    assert.equal(wrongPass.status, 401);
    assert.equal(unknownUser.status, 401);
    assert.equal(wrongPass.body.error.code, 'INVALID_CREDENTIALS');
    assert.equal(unknownUser.body.error.code, 'INVALID_CREDENTIALS');
    assert.equal(wrongPass.body.error.message, unknownUser.body.error.message);
  });

  it('11. rejects invalid login input with 400 and inactive account with 401 ACCOUNT_INACTIVE', async () => {
    const { app } = await createSeededContext();

    const invalidInput = await request(app).post('/api/v1/auth/login').send({
      email: 'bukan-email',
      password: '',
    });
    assert.equal(invalidInput.status, 400);
    assert.equal(invalidInput.body.error.code, 'VALIDATION_ERROR');

    const inactiveRes = await request(app).post('/api/v1/auth/login').send({
      email: 'nonaktif@unand.ac.id',
      password: 'InactivePass123',
    });
    assert.equal(inactiveRes.status, 401);
    assert.equal(inactiveRes.body.error.code, 'ACCOUNT_INACTIVE');
  });

  it('12. enforces dedicated authentication rate limiting on /login & /register', async () => {
    const { app } = await createSeededContext({ authRateLimitMax: 2 });

    const r1 = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: 'nadia@unand.ac.id', password: 'bad' });
    const r2 = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: 'nadia@unand.ac.id', password: 'bad' });
    const r3 = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: 'nadia@unand.ac.id', password: 'bad' });

    assert.equal(r1.status, 401);
    assert.equal(r2.status, 401);
    assert.equal(r3.status, 429);
    assert.equal(r3.body.error.code, 'RATE_LIMITED');
  });

  it('13. GET /api/v1/auth/me returns sanitized profile for customer & admin and rejects missing/malformed/invalid/expired/wrong-alg/non-UUID/missing-account/inactive tokens', async () => {
    const { app, store, customerId, adminId } = await createSeededContext();

    const custToken = signAccessToken(
      { userId: customerId, role: 'CUSTOMER' },
      TEST_JWT_CONFIG
    ).accessToken;
    const adminToken = signAccessToken(
      { userId: adminId, role: 'ADMIN' },
      TEST_JWT_CONFIG
    ).accessToken;

    // Valid customer & admin
    const custMe = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${custToken}`);
    assert.equal(custMe.status, 200);
    assert.equal(custMe.body.data.id, customerId);
    assert.equal(custMe.body.data.role, 'CUSTOMER');
    assert.equal(custMe.body.data.password_hash, undefined);

    const adminMe = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(adminMe.status, 200);
    assert.equal(adminMe.body.data.id, adminId);
    assert.equal(adminMe.body.data.role, 'ADMIN');

    // Missing token
    const missing = await request(app).get('/api/v1/auth/me');
    assert.equal(missing.status, 401);
    assert.equal(missing.body.error.code, 'UNAUTHORIZED');

    // Malformed header
    const malformed = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Basic ${custToken}`);
    assert.equal(malformed.status, 401);
    assert.equal(malformed.body.error.code, 'UNAUTHORIZED');

    // Expired token
    const expiredToken = jwt.sign({ role: 'CUSTOMER' }, TEST_JWT_CONFIG.secret, {
      algorithm: 'HS256',
      subject: customerId,
      issuer: TEST_JWT_CONFIG.issuer,
      audience: TEST_JWT_CONFIG.audience,
      expiresIn: -10,
    });
    const expiredRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${expiredToken}`);
    assert.equal(expiredRes.status, 401);
    assert.equal(expiredRes.body.error.code, 'TOKEN_EXPIRED');

    // Invalid signature
    const wrongSigToken = jwt.sign({ role: 'CUSTOMER' }, crypto.randomBytes(32).toString('hex'), {
      algorithm: 'HS256',
      subject: customerId,
      issuer: TEST_JWT_CONFIG.issuer,
      audience: TEST_JWT_CONFIG.audience,
      expiresIn: 3600,
    });
    const wrongSigRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${wrongSigToken}`);
    assert.equal(wrongSigRes.status, 401);
    assert.equal(wrongSigRes.body.error.code, 'UNAUTHORIZED');

    // Disallowed algorithm (HS512)
    const hs512Token = jwt.sign({ role: 'CUSTOMER' }, TEST_JWT_CONFIG.secret, {
      algorithm: 'HS512',
      subject: customerId,
      issuer: TEST_JWT_CONFIG.issuer,
      audience: TEST_JWT_CONFIG.audience,
      expiresIn: 3600,
    });
    const hs512Res = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${hs512Token}`);
    assert.equal(hs512Res.status, 401);
    assert.equal(hs512Res.body.error.code, 'UNAUTHORIZED');

    // Invalid UUID subject
    const badSubToken = jwt.sign({ role: 'CUSTOMER' }, TEST_JWT_CONFIG.secret, {
      algorithm: 'HS256',
      subject: 'not-a-valid-uuid',
      issuer: TEST_JWT_CONFIG.issuer,
      audience: TEST_JWT_CONFIG.audience,
      expiresIn: 3600,
    });
    const badSubRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${badSubToken}`);
    assert.equal(badSubRes.status, 401);
    assert.equal(badSubRes.body.error.code, 'UNAUTHORIZED');

    // Missing database account
    const missingUserToken = signAccessToken(
      { userId: crypto.randomUUID(), role: 'CUSTOMER' },
      TEST_JWT_CONFIG
    ).accessToken;
    const missingUserRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${missingUserToken}`);
    assert.equal(missingUserRes.status, 401);
    assert.equal(missingUserRes.body.error.code, 'UNAUTHORIZED');

    // Account deactivated AFTER token issuance -> immediately rejected with 401 ACCOUNT_INACTIVE
    store.byId.get(customerId).is_active = false;
    const deactivatedRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${custToken}`);
    assert.equal(deactivatedRes.status, 401);
    assert.equal(deactivatedRes.body.error.code, 'ACCOUNT_INACTIVE');
  });

  it('14. RBAC enforces CUSTOMER vs ADMIN boundaries and uses current DB role over stale JWT role', async () => {
    const { app, store, customerId, adminId } = await createSeededContext();

    const custToken = signAccessToken(
      { userId: customerId, role: 'CUSTOMER' },
      TEST_JWT_CONFIG
    ).accessToken;
    const adminToken = signAccessToken(
      { userId: adminId, role: 'ADMIN' },
      TEST_JWT_CONFIG
    ).accessToken;

    // CUSTOMER allowed on customer-only, forbidden on admin-only
    const c1 = await request(app)
      .get('/api/v1/_test/customer-only')
      .set('Authorization', `Bearer ${custToken}`);
    assert.equal(c1.status, 200);

    const c2 = await request(app)
      .get('/api/v1/_test/admin-only')
      .set('Authorization', `Bearer ${custToken}`);
    assert.equal(c2.status, 403);
    assert.equal(c2.body.error.code, 'FORBIDDEN');

    // ADMIN allowed on admin-only, forbidden on customer-only
    const a1 = await request(app)
      .get('/api/v1/_test/admin-only')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(a1.status, 200);

    const a2 = await request(app)
      .get('/api/v1/_test/customer-only')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(a2.status, 403);
    assert.equal(a2.body.error.code, 'FORBIDDEN');

    // Stale token says ADMIN, but DB role was demoted to CUSTOMER -> DB role wins (403)
    store.byId.get(adminId).role = 'CUSTOMER';
    const demotedRes = await request(app)
      .get('/api/v1/_test/admin-only')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(demotedRes.status, 403);
    assert.equal(demotedRes.body.error.code, 'FORBIDDEN');
  });

  it('15. database failure during authentication lookup returns 500 INTERNAL_ERROR (not fake 401)', async () => {
    const store = createInMemoryUserStore();
    const app = buildAuthTestApp({
      store,
      findUserByIdOverride: async () => {
        throw new Error('ECONNREFUSED db.internal:5432');
      },
    });

    const token = signAccessToken(
      { userId: crypto.randomUUID(), role: 'CUSTOMER' },
      TEST_JWT_CONFIG
    ).accessToken;

    const res = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${token}`);

    assert.equal(res.status, 500);
    assert.equal(res.body.error.code, 'INTERNAL_ERROR');
    assert.equal(JSON.stringify(res.body).includes('ECONNREFUSED'), false);
  });
});
