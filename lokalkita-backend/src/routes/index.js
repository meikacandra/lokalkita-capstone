import { Router } from 'express';
import { createAdminRouter } from '../modules/admin/admin.routes.js';
import { createAuthRouter } from '../modules/auth/auth.routes.js';
import { createCartRouter } from '../modules/cart/cart.routes.js';
import { createDiscoveryRouter } from '../modules/discovery/discovery.routes.js';
import { createHealthRouter } from '../modules/health/health.routes.js';
import { createUmkmRouter } from '../modules/umkm/umkm.routes.js';

export function createApiV1Router({
  checkReadiness,
  authService = null,
  authenticateMiddleware = null,
  authRateLimitConfig = undefined,
  adminService = null,
  discoveryService = null,
  umkmService = null,
  cartService = null,
}) {
  const router = Router();

  router.use('/', createHealthRouter({ checkReadiness }));

  if (authService && authenticateMiddleware) {
    router.use(
      '/auth',
      createAuthRouter({
        authService,
        authenticateMiddleware,
        authRateLimitConfig,
      })
    );
  }

  if (adminService && authenticateMiddleware) {
    router.use(
      '/admin',
      createAdminRouter({
        adminService,
        authenticateMiddleware,
      })
    );
  }

  if (discoveryService && authenticateMiddleware) {
    router.use(
      '/',
      createDiscoveryRouter({
        discoveryService,
        authenticateMiddleware,
      })
    );
  }

  if (umkmService && authenticateMiddleware) {
    router.use(
      '/umkm',
      createUmkmRouter({
        umkmService,
        authenticateMiddleware,
      })
    );
  }

  if (cartService && authenticateMiddleware) {
    router.use(
      '/cart',
      createCartRouter({
        cartService,
        authenticateMiddleware,
      })
    );
  }

  return router;
}
