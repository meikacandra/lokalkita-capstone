import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { describe, it } from 'node:test';
import request from 'supertest';
import { BACKEND_ROOT, loadDbConfig } from '../database/config/db_env.js';
import { createApp } from '../src/app.js';
import { loadRuntimeEnv } from '../src/config/env.js';

function withEnv(overrides, fn) {
  const backup = {};
  for (const key of Object.keys(overrides)) {
    backup[key] = process.env[key];
    if (overrides[key] === undefined) {
      delete process.env[key];
    } else {
      process.env[key] = overrides[key];
    }
  }
  try {
    return fn();
  } finally {
    for (const key of Object.keys(overrides)) {
      if (backup[key] === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = backup[key];
      }
    }
  }
}

describe('Phase 8A — Deployment Readiness & Cloud Security Hardening', () => {
  const validSecret = 'a'.repeat(64);
  const validRemoteDbUrl = 'postgresql://lokalkita_app.demo:dummy@db.example.com:5432/postgres';

  it('1. production runtime env defaults TRUST_PROXY=1, skipHealthRateLimit=true, and requires no migration/seed credentials', () => {
    const config = withEnv(
      {
        NODE_ENV: 'production',
        HOST: '0.0.0.0',
        PORT: '10000',
        TRUST_PROXY: undefined,
        DB_POOL_MAX: '8',
        DATABASE_URL: validRemoteDbUrl,
        DATABASE_CA_PATH: './certs/prod-ca-2021.crt',
        DATABASE_CA_CERT: undefined,
        JWT_SECRET: validSecret,
        CORS_ORIGINS: '',
        MIGRATION_DATABASE_URL: undefined,
        SEED_ADMIN_EMAIL: undefined,
        SEED_ADMIN_PASSWORD: undefined,
      },
      () => loadRuntimeEnv({ requireDatabase: true, requireJwt: true })
    );

    assert.equal(config.nodeEnv, 'production');
    assert.equal(config.host, '0.0.0.0');
    assert.equal(config.port, 10000);
    assert.equal(config.trustProxy, 1);
    assert.equal(config.dbPoolMax, 8);
    assert.equal(config.skipHealthRateLimit, true);
    assert.deepEqual(config.corsOrigins, []);
    assert.equal(config.database.role, 'runtime');
    assert.equal(config.database.ssl.rejectUnauthorized, true);
    assert.equal(config.database.hasCustomCa, true);
  });

  it('2. rejects invalid TRUST_PROXY values (negative, non-integer, or boolean string "true")', () => {
    for (const badValue of ['-1', 'true', '99']) {
      assert.throws(
        () =>
          withEnv(
            {
              NODE_ENV: 'production',
              TRUST_PROXY: badValue,
              DATABASE_URL: validRemoteDbUrl,
              DATABASE_CA_PATH: './certs/prod-ca-2021.crt',
              DATABASE_CA_CERT: undefined,
              JWT_SECRET: validSecret,
            },
            () => loadRuntimeEnv({ requireDatabase: false, requireJwt: true })
          ),
        /TRUST_PROXY/
      );
    }
  });

  it('3. DATABASE_CA_CERT accepts valid PEM/base64 public CA and rejects PRIVATE KEY while preserving rejectUnauthorized=true', () => {
    const realCaPem = fs.readFileSync(path.join(BACKEND_ROOT, 'certs', 'prod-ca-2021.crt'), 'utf8');
    const realCaBase64 = Buffer.from(realCaPem, 'utf8').toString('base64');

    const dbCfg = withEnv(
      {
        DATABASE_URL: validRemoteDbUrl,
        DATABASE_CA_PATH: '',
        DATABASE_CA_CERT: realCaBase64,
      },
      () => loadDbConfig({ role: 'runtime' })
    );
    assert.equal(dbCfg.ssl.rejectUnauthorized, true);
    assert.equal(dbCfg.hasCustomCa, true);
    assert.ok(dbCfg.ssl.ca.includes('BEGIN CERTIFICATE'));

    const fakePemKey = [
      '-----BEGIN ',
      'PRIVATE KEY-----\nabc\n-----END ',
      'PRIVATE KEY-----',
    ].join('');
    assert.throws(
      () =>
        withEnv(
          {
            DATABASE_URL: validRemoteDbUrl,
            DATABASE_CA_PATH: '',
            DATABASE_CA_CERT: fakePemKey,
          },
          () => loadDbConfig({ role: 'runtime' })
        ),
      /private key/i
    );
  });

  it('4. production skipHealthRateLimit exempts /api/v1/health for Render probes while still rate-limiting /api/v1/ready and honoring trustProxy=1', async () => {
    const app = createApp({
      trustProxy: 1,
      skipHealthRateLimit: true,
      rateLimitConfig: { windowMs: 60000, max: 2 },
      checkReadiness: async () => true,
    });

    assert.equal(app.get('trust proxy'), 1);

    // Health checks pass continuously even beyond global rate limit max=2
    for (let i = 0; i < 4; i++) {
      const h = await request(app).get('/api/v1/health').set('X-Forwarded-For', '203.0.113.10');
      assert.equal(h.status, 200);
    }

    // Other /api/v1 endpoints remain rate-limited per client IP behind 1 proxy hop
    const r1 = await request(app).get('/api/v1/ready').set('X-Forwarded-For', '203.0.113.10');
    const r2 = await request(app).get('/api/v1/ready').set('X-Forwarded-For', '203.0.113.10');
    const r3 = await request(app).get('/api/v1/ready').set('X-Forwarded-For', '203.0.113.10');
    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);
    assert.equal(r3.status, 429);
    assert.equal(r3.body.error.code, 'RATE_LIMITED');

    // A different client IP behind the proxy has its own rate-limit bucket
    const rOtherIp = await request(app).get('/api/v1/ready').set('X-Forwarded-For', '203.0.113.99');
    assert.equal(rOtherIp.status, 200);
  });
});
