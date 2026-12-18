import { Router } from 'express';
import { authorizeRoles } from '../../middlewares/authorize.js';
import { validateRequest } from '../../middlewares/validate.js';
import { validateUuidParam } from '../../utils/constants.js';
import { createUmkmController } from './umkm.controller.js';
import { listUmkmProductsQuerySchema, listUmkmQuerySchema } from './umkm.validation.js';

export function createUmkmRouter({ umkmService, authenticateMiddleware }) {
  const router = Router();
  const controller = createUmkmController({ umkmService });
  const requireCustomerOrAdmin = [authenticateMiddleware, authorizeRoles('CUSTOMER', 'ADMIN')];

  router.get(
    '/',
    ...requireCustomerOrAdmin,
    validateRequest({ query: listUmkmQuerySchema }),
    controller.listUmkm
  );

  router.get('/:id', ...requireCustomerOrAdmin, validateUuidParam('id'), controller.getUmkmById);

  router.get(
    '/:id/products',
    ...requireCustomerOrAdmin,
    validateUuidParam('id'),
    validateRequest({ query: listUmkmProductsQuerySchema }),
    controller.listUmkmProducts
  );

  return router;
}
