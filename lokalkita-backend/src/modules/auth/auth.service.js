import bcrypt from 'bcrypt';
import { AppError } from '../../utils/app_error.js';
import { signAccessToken } from '../../utils/jwt.js';

function formatPublicUser(row) {
  return {
    id: row.id,
    fullName: row.full_name,
    email: row.email,
    role: row.role,
    createdAt:
      row.created_at instanceof Date
        ? row.created_at.toISOString()
        : row.created_at,
  };
}

/**
 * Factory for authentication domain services (register & login).
 * Uses parameterized SQL queries against the restricted runtime pg.Pool.
 */
export function createAuthService({
  pool,
  jwtConfig,
  bcryptRounds = 12,
  userStore = null,
}) {
  let cachedDummyHashPromise = null;

  function getDummyHash() {
    if (!cachedDummyHashPromise) {
      cachedDummyHashPromise = bcrypt.hash('lokalkita-timing-mitigation-dummy', bcryptRounds);
    }
    return cachedDummyHashPromise;
  }

  const store = userStore || {
    async createCustomer({ fullName, email, passwordHash }) {
      const result = await pool.query(
        `
        INSERT INTO public.users (full_name, email, password_hash, role, is_active)
        VALUES ($1, $2, $3, 'CUSTOMER', TRUE)
        RETURNING id, full_name, email, role, created_at
        `,
        [fullName, email, passwordHash]
      );
      return result.rows[0];
    },

    async findByEmail(email) {
      const result = await pool.query(
        `
        SELECT id, full_name, email, password_hash, role, is_active, created_at
        FROM public.users
        WHERE email = $1
        `,
        [email]
      );
      return result.rows[0] || null;
    },
  };

  return {
    async registerCustomer({ fullName, email, password }) {
      const passwordHash = await bcrypt.hash(password, bcryptRounds);

      try {
        const created = await store.createCustomer({
          fullName,
          email,
          passwordHash,
        });

        return {
          user: formatPublicUser(created),
          message: 'Pendaftaran berhasil. Silakan masuk menggunakan akun Anda.',
        };
      } catch (err) {
        if (err?.code === '23505') {
          throw new AppError(409, 'EMAIL_ALREADY_EXISTS', 'Email sudah terdaftar.');
        }
        throw err;
      }
    },

    async login({ email, password }) {
      const userRow = await store.findByEmail(email);

      if (!userRow) {
        const dummyHash = await getDummyHash();
        await bcrypt.compare(password, dummyHash);
        throw new AppError(401, 'INVALID_CREDENTIALS', 'Email atau kata sandi salah.');
      }

      const passwordMatches = await bcrypt.compare(password, userRow.password_hash);
      if (!passwordMatches) {
        throw new AppError(401, 'INVALID_CREDENTIALS', 'Email atau kata sandi salah.');
      }

      if (!userRow.is_active) {
        throw new AppError(
          401,
          'ACCOUNT_INACTIVE',
          'Akun Anda tidak aktif. Hubungi admin LokalKita.'
        );
      }

      const tokenInfo = signAccessToken(
        { userId: userRow.id, role: userRow.role },
        jwtConfig
      );

      return {
        ...tokenInfo,
        user: formatPublicUser(userRow),
      };
    },
  };
}
