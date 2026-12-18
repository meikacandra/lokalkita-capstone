import { sendPaginated, sendSuccess } from '../../utils/api_response.js';

export function createDiscoveryController({ discoveryService }) {
  return {
    async getHome(req, res) {
      const data = await discoveryService.getHome(req.validatedQuery);
      return sendSuccess(res, data, 200);
    },

    async listProducts(req, res) {
      const { items, meta } = await discoveryService.listProducts(req.validatedQuery);
      return sendPaginated(res, items, meta, 200);
    },

    async getProductById(req, res) {
      const product = await discoveryService.getProductById(req.params.id);
      return sendSuccess(res, product, 200);
    },

    async listCategories(_req, res) {
      const categories = await discoveryService.listCategories();
      return sendSuccess(res, categories, 200);
    },

    async listDistricts(req, res) {
      const districts = await discoveryService.listDistricts(req.validatedQuery);
      return sendSuccess(res, districts, 200);
    },
  };
}
