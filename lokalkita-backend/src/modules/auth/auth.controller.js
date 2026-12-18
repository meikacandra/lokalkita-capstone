import { sendSuccess } from '../../utils/api_response.js';

export function createAuthController({ authService }) {
  return {
    async register(req, res) {
      const data = await authService.registerCustomer(req.body);
      return sendSuccess(res, data, 201);
    },

    async login(req, res) {
      const data = await authService.login(req.body);
      return sendSuccess(res, data, 200);
    },

    getMe(req, res) {
      return sendSuccess(res, req.user, 200);
    },
  };
}
