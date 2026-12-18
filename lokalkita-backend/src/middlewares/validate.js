import { ZodError } from 'zod';
import { AppError } from '../utils/app_error.js';

export function formatZodDetails(zodError) {
  return zodError.issues.map((issue) => ({
    field: issue.path.length > 0 ? issue.path.join('.') : 'request',
    code: String(issue.code || 'INVALID_VALUE').toUpperCase(),
    message: issue.message,
  }));
}

/**
 * Reusable Zod validation middleware for Express routes (body, query, params).
 */
export function validateRequest({ body, query, params } = {}) {
  return (req, _res, next) => {
    try {
      if (params) {
        req.params = params.parse(req.params);
      }
      if (query) {
        req.validatedQuery = query.parse(req.query);
      }
      if (body) {
        req.body = body.parse(req.body);
      }
      return next();
    } catch (err) {
      if (err instanceof ZodError) {
        return next(
          new AppError(
            400,
            'VALIDATION_ERROR',
            'Input tidak valid.',
            formatZodDetails(err)
          )
        );
      }
      return next(err);
    }
  };
}
