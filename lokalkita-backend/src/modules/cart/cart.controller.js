import { sendSuccess } from '../../utils/api_response.js';

export function createCartController({ cartService }) {
  return {
    async validateCart(req, res) {
      const data = await cartService.validateCart(req.body);
      return sendSuccess(res, data, 200);
    },
  };
}
