import { Router } from 'express';
import { createHealthController } from './health.controller.js';

export function createHealthRouter({ checkReadiness }) {
  const router = Router();
  const controller = createHealthController({ checkReadiness });

  router.get('/health', controller.getHealth);
  router.get('/ready', controller.getReadiness);

  return router;
}
