import { Router } from 'express';
import { authorizeRoles } from '../../middlewares/authorize.js';
import { validateRequest } from '../../middlewares/validate.js';
import { validateUuidParam } from '../../utils/constants.js';
import { createAdminController } from './admin.controller.js';
import {
  adminCreateProductBodySchema,
  adminCreateUmkmBodySchema,
  adminListProductsQuerySchema,
  adminListUmkmQuerySchema,
  adminUpdateProductBodySchema,
  adminUpdateUmkmBodySchema,
} from './admin.validation.js';

export function createAdminRouter({ adminService, authenticateMiddleware }) {
  const router = Router();
  const controller = createAdminController({ adminService });

  // Every Admin endpoint strictly requires authenticated active user with current DB role ADMIN
  router.use(authenticateMiddleware, authorizeRoles('ADMIN'));

  // Admin UMKM Management (4 endpoints)
  router.get('/umkm', validateRequest({ query: adminListUmkmQuerySchema }), controller.listUmkm);
  router.post('/umkm', validateRequest({ body: adminCreateUmkmBodySchema }), controller.createUmkm);
  router.get('/umkm/:id', validateUuidParam('id'), controller.getUmkmById);
  router.patch(
    '/umkm/:id',
    validateUuidParam('id'),
    validateRequest({ body: adminUpdateUmkmBodySchema }),
    controller.updateUmkm
  );

  // Admin Product Management (4 endpoints)
  router.get(
    '/products',
    validateRequest({ query: adminListProductsQuerySchema }),
    controller.listProducts
  );
  router.post(
    '/products',
    validateRequest({ body: adminCreateProductBodySchema }),
    controller.createProduct
  );
  router.get('/products/:id', validateUuidParam('id'), controller.getProductById);
  router.patch(
    '/products/:id',
    validateUuidParam('id'),
    validateRequest({ body: adminUpdateProductBodySchema }),
    controller.updateProduct
  );

  return router;
}
