import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import { validateRequest } from '../../middlewares/validate.js';
import { sendError } from '../../utils/api_response.js';
import { createAuthController } from './auth.controller.js';
import {
  loginBodySchema,
  registerBodySchema,
  rejectPublicRoleInjection,
} from './auth.validation.js';

export function createAuthRouter({
  authService,
  authenticateMiddleware,
  authRateLimitConfig = { windowMs: 15 * 60 * 1000, max: 15 },
}) {
  const router = Router();
  const controller = createAuthController({ authService });

  const authRateLimiter = rateLimit({
    windowMs: authRateLimitConfig.windowMs,
    limit: authRateLimitConfig.max,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler(_req, res) {
      return sendError(res, {
        statusCode: 429,
        code: 'RATE_LIMITED',
        message: 'Terlalu banyak percobaan autentikasi. Silakan coba lagi beberapa saat.',
        details: [],
      });
    },
  });

  router.post(
    '/register',
    authRateLimiter,
    rejectPublicRoleInjection,
    validateRequest({ body: registerBodySchema }),
    controller.register
  );

  router.post(
    '/login',
    authRateLimiter,
    validateRequest({ body: loginBodySchema }),
    controller.login
  );

  router.get('/me', authenticateMiddleware, controller.getMe);

  return router;
}
