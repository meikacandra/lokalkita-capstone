import { sendError } from '../utils/api_response.js';

export function notFoundMiddleware(_req, res) {
  return sendError(res, {
    statusCode: 404,
    code: 'NOT_FOUND',
    message: 'Endpoint tidak ditemukan.',
    details: [],
  });
}
