import { AppError } from '../utils/app_error.js';
import { verifyAccessToken } from '../utils/jwt.js';

function extractBearerToken(authorizationHeader) {
  if (typeof authorizationHeader !== 'string') {
    throw new AppError(401, 'UNAUTHORIZED', 'Header Authorization Bearer wajib disertakan.');
  }

  const parts = authorizationHeader.split(' ');
  if (parts.length !== 2 || parts[0] !== 'Bearer' || parts[1].trim().length === 0) {
    throw new AppError(401, 'UNAUTHORIZED', 'Format header Authorization Bearer tidak valid.');
  }

  return parts[1];
}

/**
 * Creates reusable Bearer JWT authentication middleware.
 * Always verifies HS256 signature + expiry AND fetches current active account & role from PostgreSQL.
 * Infrastructure DB errors propagate to the centralized 500 error handler instead of masquerading as 401.
 */
export function createAuthenticateMiddleware({ pool, jwtConfig, findUserById = null }) {
  const lookupUser =
    findUserById ||
    (async (userId) => {
      const result = await pool.query(
        `
        SELECT id, full_name, email, role, is_active, created_at
        FROM public.users
        WHERE id = $1
        `,
        [userId]
      );
      return result.rows[0] || null;
    });

  return async function authenticateMiddleware(req, _res, next) {
    try {
      const token = extractBearerToken(req.headers.authorization);
      const verified = verifyAccessToken(token, jwtConfig);

      const userRow = await lookupUser(verified.userId);
      if (!userRow) {
        return next(new AppError(401, 'UNAUTHORIZED', 'Akun tidak ditemukan atau sesi tidak valid.'));
      }

      if (!userRow.is_active) {
        return next(
          new AppError(
            401,
            'ACCOUNT_INACTIVE',
            'Akun Anda tidak aktif. Hubungi admin LokalKita.'
          )
        );
      }

      // Always attach sanitized account data using the CURRENT database role (never password_hash).
      req.user = Object.freeze({
        id: userRow.id,
        fullName: userRow.full_name,
        email: userRow.email,
        role: userRow.role,
        createdAt:
          userRow.created_at instanceof Date
            ? userRow.created_at.toISOString()
            : userRow.created_at,
      });

      return next();
    } catch (err) {
      return next(err);
    }
  };
}
