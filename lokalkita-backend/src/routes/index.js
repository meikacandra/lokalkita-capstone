import { Router } from 'express';
import { createHealthRouter } from '../modules/health/health.routes.js';

export function createApiV1Router({ checkReadiness }) {
  const router = Router();

  router.use('/', createHealthRouter({ checkReadiness }));

  return router;
}
