import jwt from 'jsonwebtoken';
import { AppError } from './app_error.js';

const ALLOWED_JWT_ALGORITHM = 'HS256';
const DEFAULT_ISSUER = 'lokalkita-api';
const DEFAULT_AUDIENCE = 'lokalkita-clients';
const ALLOWED_ROLES = new Set(['CUSTOMER', 'ADMIN']);
const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const DURATION_MULTIPLIERS = {
  s: 1,
  m: 60,
  h: 3600,
  d: 86400,
};

/**
 * Validates and converts JWT_EXPIRES_IN (e.g., "24h", "30m", "3600s", or integer seconds)
 * into a positive integer number of seconds.
 */
export function parseExpiresInToSeconds(rawValue) {
  if (typeof rawValue === 'number' && Number.isInteger(rawValue) && rawValue > 0) {
    return rawValue;
  }

  if (typeof rawValue !== 'string') {
    throw new Error('Konfigurasi JWT_EXPIRES_IN tidak valid.');
  }

  const trimmed = rawValue.trim();
  if (/^\d+$/.test(trimmed)) {
    const seconds = Number(trimmed);
    if (Number.isSafeInteger(seconds) && seconds > 0 && seconds <= 30 * 86400) {
      return seconds;
    }
    throw new Error('Konfigurasi JWT_EXPIRES_IN di luar rentang yang diizinkan.');
  }

  const match = /^(\d+)([smhd])$/i.exec(trimmed);
  if (!match) {
    throw new Error(
      'Format JWT_EXPIRES_IN tidak valid. Gunakan format seperti 24h, 30m, 3600s, atau 7d.'
    );
  }

  const amount = Number(match[1]);
  const unit = match[2].toLowerCase();
  const totalSeconds = amount * DURATION_MULTIPLIERS[unit];

  if (!Number.isSafeInteger(totalSeconds) || totalSeconds <= 0 || totalSeconds > 30 * 86400) {
    throw new Error('Nilai JWT_EXPIRES_IN harus antara 1 detik hingga 30 hari.');
  }

  return totalSeconds;
}

/**
 * Signs a minimal HS256 access token with subject=userId, role, issuer, audience, and expiry.
 * Never embeds passwords, password hashes, or sensitive configuration.
 */
export function signAccessToken({ userId, role }, jwtConfig) {
  if (!jwtConfig?.secret) {
    throw new Error('JWT_SECRET belum dikonfigurasi.');
  }
  if (!UUID_REGEX.test(String(userId || ''))) {
    throw new Error('Subject userId untuk JWT harus berupa UUID valid.');
  }
  if (!ALLOWED_ROLES.has(role)) {
    throw new Error('Role untuk JWT harus CUSTOMER atau ADMIN.');
  }

  const expiresInSeconds =
    jwtConfig.expiresInSeconds ?? parseExpiresInToSeconds(jwtConfig.expiresIn || '24h');
  const issuer = jwtConfig.issuer || DEFAULT_ISSUER;
  const audience = jwtConfig.audience || DEFAULT_AUDIENCE;

  const accessToken = jwt.sign({ role }, jwtConfig.secret, {
    algorithm: ALLOWED_JWT_ALGORITHM,
    subject: userId,
    issuer,
    audience,
    expiresIn: expiresInSeconds,
  });

  const decoded = jwt.verify(accessToken, jwtConfig.secret, {
    algorithms: [ALLOWED_JWT_ALGORITHM],
    issuer,
    audience,
  });

  const expiresAt = new Date(decoded.exp * 1000).toISOString();

  return {
    accessToken,
    tokenType: 'Bearer',
    expiresIn: expiresInSeconds,
    expiresAt,
  };
}

/**
 * Strictly verifies HS256 signature, issuer, audience, expiration, and UUID subject claim.
 * Never uses jwt.decode as a substitute for signature verification.
 */
export function verifyAccessToken(token, jwtConfig) {
  if (!jwtConfig?.secret) {
    throw new Error('JWT_SECRET belum dikonfigurasi.');
  }

  const issuer = jwtConfig.issuer || DEFAULT_ISSUER;
  const audience = jwtConfig.audience || DEFAULT_AUDIENCE;

  let payload;
  try {
    payload = jwt.verify(token, jwtConfig.secret, {
      algorithms: [ALLOWED_JWT_ALGORITHM],
      issuer,
      audience,
    });
  } catch (err) {
    if (err?.name === 'TokenExpiredError') {
      throw new AppError(
        401,
        'TOKEN_EXPIRED',
        'Sesi Anda telah kedaluwarsa. Silakan masuk kembali.'
      );
    }
    throw new AppError(401, 'UNAUTHORIZED', 'Token autentikasi tidak valid.');
  }

  if (!payload || typeof payload !== 'object') {
    throw new AppError(401, 'UNAUTHORIZED', 'Token autentikasi tidak valid.');
  }

  if (typeof payload.sub !== 'string' || !UUID_REGEX.test(payload.sub)) {
    throw new AppError(401, 'UNAUTHORIZED', 'Token autentikasi tidak valid.');
  }

  if (typeof payload.role !== 'string' || !ALLOWED_ROLES.has(payload.role)) {
    throw new AppError(401, 'UNAUTHORIZED', 'Token autentikasi tidak valid.');
  }

  return {
    userId: payload.sub,
    tokenRole: payload.role,
    iat: payload.iat,
    exp: payload.exp,
  };
}
