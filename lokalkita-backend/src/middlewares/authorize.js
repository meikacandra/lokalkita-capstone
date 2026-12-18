import { AppError } from '../utils/app_error.js';

export const ALLOWED_SYSTEM_ROLES = Object.freeze(['CUSTOMER', 'ADMIN']);

/**
 * Reusable Role-Based Access Control (RBAC) middleware.
 * Must run AFTER authenticate middleware and relies strictly on req.user.role loaded from PostgreSQL.
 */
export function authorizeRoles(...allowedRoles) {
  if (allowedRoles.length === 0) {
    throw new Error('authorizeRoles memerlukan minimal satu role yang diizinkan.');
  }

  for (const role of allowedRoles) {
    if (!ALLOWED_SYSTEM_ROLES.includes(role)) {
      throw new Error(
        `Role tidak valid untuk RBAC: "${role}". Hanya CUSTOMER dan ADMIN yang diizinkan.`
      );
    }
  }

  const allowedSet = new Set(allowedRoles);

  return function roleAuthorizationMiddleware(req, _res, next) {
    if (!req.user) {
      return next(
        new AppError(401, 'UNAUTHORIZED', 'Autentikasi diperlukan untuk mengakses endpoint ini.')
      );
    }

    if (!allowedSet.has(req.user.role)) {
      return next(
        new AppError(
          403,
          'FORBIDDEN',
          'Anda tidak memiliki izin untuk mengakses sumber daya ini.'
        )
      );
    }

    return next();
  };
}
