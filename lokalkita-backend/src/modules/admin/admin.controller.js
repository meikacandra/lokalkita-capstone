import { sendPaginated, sendSuccess } from '../../utils/api_response.js';

export function createAdminController({ adminService }) {
  return {
    async listUmkm(req, res) {
      const { items, meta } = await adminService.listUmkm(req.validatedQuery);
      return sendPaginated(res, items, meta, 200);
    },

    async createUmkm(req, res) {
      const created = await adminService.createUmkm(req.body);
      return sendSuccess(res, created, 201);
    },

    async getUmkmById(req, res) {
      const umkm = await adminService.getUmkmById(req.params.id);
      return sendSuccess(res, umkm, 200);
    },

    async updateUmkm(req, res) {
      const updated = await adminService.updateUmkm(req.params.id, req.body);
      return sendSuccess(res, updated, 200);
    },

    async listProducts(req, res) {
      const { items, meta } = await adminService.listProducts(req.validatedQuery);
      return sendPaginated(res, items, meta, 200);
    },

    async createProduct(req, res) {
      const created = await adminService.createProduct(req.body);
      return sendSuccess(res, created, 201);
    },

    async getProductById(req, res) {
      const product = await adminService.getProductById(req.params.id);
      return sendSuccess(res, product, 200);
    },

    async updateProduct(req, res) {
      const updated = await adminService.updateProduct(req.params.id, req.body);
      return sendSuccess(res, updated, 200);
    },
  };
}
