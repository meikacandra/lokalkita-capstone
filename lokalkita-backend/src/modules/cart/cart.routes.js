import { Router } from 'express';
import { authorizeRoles } from '../../middlewares/authorize.js';
import { createCartController } from './cart.controller.js';
import { validateCartRequestMiddleware } from './cart.validation.js';

export function createCartRouter({ cartService, authenticateMiddleware }) {
  const router = Router();
  const controller = createCartController({ cartService });

  // Exclusively accessible by authenticated active CUSTOMER accounts (ADMIN receives 403 FORBIDDEN)
  router.post(
    '/validate',
    authenticateMiddleware,
    authorizeRoles('CUSTOMER'),
    validateCartRequestMiddleware,
    controller.validateCart
  );

  return router;
}
