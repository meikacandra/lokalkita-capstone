import { ZodError } from 'zod';
import { sanitizeErrorMessage } from '../../database/config/db_env.js';
import { sendError } from '../utils/api_response.js';
import { AppError } from '../utils/app_error.js';
import { formatZodDetails } from './validate.js';

/**
 * Centralized Express error handler.
 * Guarantees standard JSON envelope and prevents leaking stack traces, SQL, or secrets.
 */
export function errorHandlerMiddleware(err, _req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  if (err?.type === 'entity.too.large' || err?.status === 413 || err?.statusCode === 413) {
    return sendError(res, {
      statusCode: 413,
      code: 'PAYLOAD_TOO_LARGE',
      message: 'Ukuran request body melebihi batas maksimum 100KB.',
      details: [],
    });
  }

  if (
    err?.type === 'entity.parse.failed' ||
    (err instanceof SyntaxError && (err.status === 400 || err.statusCode === 400))
  ) {
    return sendError(res, {
      statusCode: 400,
      code: 'INVALID_JSON',
      message: 'Format JSON pada request body tidak valid.',
      details: [],
    });
  }

  if (err instanceof AppError) {
    return sendError(res, {
      statusCode: err.statusCode,
      code: err.code,
      message: err.message,
      details: err.details,
      extra: err.extra,
    });
  }

  if (err instanceof ZodError) {
    return sendError(res, {
      statusCode: 400,
      code: 'VALIDATION_ERROR',
      message: 'Input tidak valid.',
      details: formatZodDetails(err),
    });
  }

  console.error(`[UNHANDLED_ERROR] ${sanitizeErrorMessage(err)}`);

  return sendError(res, {
    statusCode: 500,
    code: 'INTERNAL_ERROR',
    message: 'Terjadi kesalahan internal pada server.',
    details: [],
  });
}
