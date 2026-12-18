import { sendError, sendSuccess } from '../../utils/api_response.js';

/**
 * Factory for health & readiness controllers.
 * Accepts an injectable checkReadiness function for clean testing without mutating live DB.
 */
export function createHealthController({ checkReadiness }) {
  return {
    getHealth(_req, res) {
      return sendSuccess(res, {
        status: 'ok',
        service: 'lokalkita-api',
        timestamp: new Date().toISOString(),
      });
    },

    async getReadiness(_req, res) {
      let isReady = false;
      try {
        isReady = Boolean(await checkReadiness());
      } catch {
        isReady = false;
      }

      if (!isReady) {
        return sendError(res, {
          statusCode: 503,
          code: 'SERVICE_UNAVAILABLE',
          message: 'Layanan sementara tidak siap menerima permintaan.',
          details: [],
        });
      }

      return sendSuccess(res, {
        status: 'ready',
        dependencies: {
          database: 'up',
        },
        timestamp: new Date().toISOString(),
      });
    },
  };
}
