import cors from 'cors';
import express from 'express';
import { rateLimit } from 'express-rate-limit';
import helmet from 'helmet';
import { createAuthenticateMiddleware } from './middlewares/authenticate.js';
import { authorizeRoles } from './middlewares/authorize.js';
import { errorHandlerMiddleware } from './middlewares/error_handler.js';
import { notFoundMiddleware } from './middlewares/not_found.js';
import { createAdminService } from './modules/admin/admin.service.js';
import { createAuthService } from './modules/auth/auth.service.js';
import { createCartService } from './modules/cart/cart.service.js';
import { createDiscoveryService } from './modules/discovery/discovery.service.js';
import { createUmkmService } from './modules/umkm/umkm.service.js';
import { createApiV1Router } from './routes/index.js';
import { sendError } from './utils/api_response.js';

/**
 * Builds an Express application instance without starting a network listener.
 * Independently importable for Supertest and integration tests.
 */
export function createApp({
  corsOrigins = [],
  rateLimitConfig = { windowMs: 15 * 60 * 1000, max: 100 },
  authRateLimitConfig = { windowMs: 15 * 60 * 1000, max: 15 },
  trustProxy = 0,
  skipHealthRateLimit = false,
  checkReadiness = async () => false,
  pool = null,
  jwtConfig = null,
  bcryptRounds = 12,
  authUserStore = null,
  findUserById = null,
  adminService: injectedAdminService = null,
  discoveryService: injectedDiscoveryService = null,
  umkmService: injectedUmkmService = null,
  cartService: injectedCartService = null,
  cartStore = null,
  mountTestRoutes = null,
} = {}) {
  const app = express();
  const allowedOrigins = new Set(corsOrigins);

  // Disable unnecessary framework-identifying header
  app.disable('x-powered-by');

  // Trust only the explicitly verified reverse-proxy hop count (e.g., 1 on Render; 0/false locally).
  // Never blindly set trust proxy = true to prevent arbitrary X-Forwarded-For spoofing.
  app.set('trust proxy', trustProxy > 0 ? trustProxy : false);

  // Security headers
  app.use(helmet());

  // Restricted browser CORS allowlist; native clients (Flutter, Postman, curl)
  // without an Origin header are allowed without granting unrestricted browser CORS.
  app.use(
    cors({
      origin(origin, callback) {
        if (!origin) {
          return callback(null, true);
        }
        if (allowedOrigins.has(origin)) {
          return callback(null, true);
        }
        return callback(null, false);
      },
      methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'Accept'],
      credentials: false,
      optionsSuccessStatus: 204,
    })
  );

  // Global rate limiting with standard JSON error envelope
  const globalLimiter = rateLimit({
    windowMs: rateLimitConfig.windowMs,
    limit: rateLimitConfig.max,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    skip: (req) => skipHealthRateLimit && req.path === '/health',
    handler(_req, res) {
      return sendError(res, {
        statusCode: 429,
        code: 'RATE_LIMITED',
        message: 'Terlalu banyak permintaan. Silakan coba lagi beberapa saat.',
        details: [],
      });
    },
  });
  app.use('/api/v1', globalLimiter);

  // Strict JSON body size limit (100kb per API Contract)
  app.use(express.json({ limit: '100kb' }));

  // Build auth services & reusable auth middleware when JWT + DB/test store are configured
  let authService = null;
  let authenticateMiddleware = null;
  if (jwtConfig?.secret && (pool || (authUserStore && findUserById))) {
    authService = createAuthService({
      pool,
      jwtConfig,
      bcryptRounds,
      userStore: authUserStore,
    });
    authenticateMiddleware = createAuthenticateMiddleware({
      pool,
      jwtConfig,
      findUserById,
    });
  }

  const adminService = injectedAdminService || (pool ? createAdminService({ pool }) : null);
  const discoveryService =
    injectedDiscoveryService || (pool ? createDiscoveryService({ pool }) : null);
  const umkmService = injectedUmkmService || (pool ? createUmkmService({ pool }) : null);
  const cartService =
    injectedCartService || (pool || cartStore ? createCartService({ pool, cartStore }) : null);

  // Mount /api/v1 routes
  app.use(
    '/api/v1',
    createApiV1Router({
      checkReadiness,
      authService,
      authenticateMiddleware,
      authRateLimitConfig,
      adminService,
      discoveryService,
      umkmService,
      cartService,
    })
  );

  // Optional hook strictly for unit-testing middleware & RBAC behavior in automated tests
  if (typeof mountTestRoutes === 'function') {
    mountTestRoutes(app, { authenticateMiddleware, authorizeRoles });
  }

  // Fallback 404 JSON & centralized error handling
  app.use(notFoundMiddleware);
  app.use(errorHandlerMiddleware);

  return app;
}
