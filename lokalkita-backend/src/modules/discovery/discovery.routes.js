import { Router } from 'express';
import { authorizeRoles } from '../../middlewares/authorize.js';
import { validateRequest } from '../../middlewares/validate.js';
import { validateUuidParam } from '../../utils/constants.js';
import { createDiscoveryController } from './discovery.controller.js';
import {
  homeQuerySchema,
  listDistrictsQuerySchema,
  listProductsQuerySchema,
} from './discovery.validation.js';

export function createDiscoveryRouter({ discoveryService, authenticateMiddleware }) {
  const router = Router();
  const controller = createDiscoveryController({ discoveryService });
  const requireCustomerOrAdmin = [authenticateMiddleware, authorizeRoles('CUSTOMER', 'ADMIN')];

  router.get(
    '/home',
    ...requireCustomerOrAdmin,
    validateRequest({ query: homeQuerySchema }),
    controller.getHome
  );

  router.get(
    '/products',
    ...requireCustomerOrAdmin,
    validateRequest({ query: listProductsQuerySchema }),
    controller.listProducts
  );

  router.get(
    '/products/:id',
    ...requireCustomerOrAdmin,
    validateUuidParam('id'),
    controller.getProductById
  );

  router.get('/categories', ...requireCustomerOrAdmin, controller.listCategories);

  router.get(
    '/districts',
    ...requireCustomerOrAdmin,
    validateRequest({ query: listDistrictsQuerySchema }),
    controller.listDistricts
  );

  return router;
}
