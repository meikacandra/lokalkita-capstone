import { Router } from 'express';
import { createAuthRouter } from '../modules/auth/auth.routes.js';
import { createHealthRouter } from '../modules/health/health.routes.js';

export function createApiV1Router({
  checkReadiness,
  authService = null,
  authenticateMiddleware = null,
  authRateLimitConfig = undefined,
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

  return router;
}
