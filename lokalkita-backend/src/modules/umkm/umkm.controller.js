import { sendPaginated, sendSuccess } from '../../utils/api_response.js';

export function createUmkmController({ umkmService }) {
  return {
    async listUmkm(req, res) {
      const { items, meta } = await umkmService.listUmkm(req.validatedQuery);
      return sendPaginated(res, items, meta, 200);
    },

    async getUmkmById(req, res) {
      const umkm = await umkmService.getUmkmById(req.params.id);
      return sendSuccess(res, umkm, 200);
    },

    async listUmkmProducts(req, res) {
      const { items, meta } = await umkmService.listUmkmProducts(
        req.params.id,
        req.validatedQuery
      );
      return sendPaginated(res, items, meta, 200);
    },
  };
}
