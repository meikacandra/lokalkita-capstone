import { z } from 'zod';
import { AppError } from '../../utils/app_error.js';

const EMAIL_REGEX = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/;

const normalizedEmailSchema = z
  .string({ error: 'Email wajib diisi.' })
  .trim()
  .min(1, 'Email wajib diisi.')
  .max(255, 'Email maksimal 255 karakter.')
  .regex(EMAIL_REGEX, 'Format email tidak valid.')
  .transform((value) => value.toLowerCase());

/**
 * Password schema intentionally does NOT trim or normalize passwords.
 * Enforces bcrypt's 72-byte UTF-8 maximum to prevent silent truncation.
 */
const registerPasswordSchema = z
  .string({ error: 'Kata sandi wajib diisi.' })
  .min(8, 'Kata sandi minimal 8 karakter.')
  .refine(
    (value) => Buffer.byteLength(value, 'utf8') <= 72,
    'Kata sandi maksimal 72 byte UTF-8.'
  );

const loginPasswordSchema = z
  .string({ error: 'Kata sandi wajib diisi.' })
  .min(1, 'Kata sandi wajib diisi.')
  .refine(
    (value) => Buffer.byteLength(value, 'utf8') <= 72,
    'Kata sandi melebihi batas panjang yang diizinkan.'
  );

export const registerBodySchema = z
  .object({
    fullName: z
      .string({ error: 'Nama lengkap wajib diisi.' })
      .trim()
      .min(2, 'Nama lengkap minimal 2 karakter.')
      .max(120, 'Nama lengkap maksimal 120 karakter.'),
    email: normalizedEmailSchema,
    password: registerPasswordSchema,
  })
  .strict();

export const loginBodySchema = z
  .object({
    email: normalizedEmailSchema,
    password: loginPasswordSchema,
  })
  .strict();

/**
 * Explicitly rejects any attempt to inject a role field during public registration
 * with 403 ROLE_ASSIGNMENT_FORBIDDEN per API Contract section 7.1.
 */
export function rejectPublicRoleInjection(req, _res, next) {
  if (
    req.body &&
    typeof req.body === 'object' &&
    !Array.isArray(req.body) &&
    Object.prototype.hasOwnProperty.call(req.body, 'role')
  ) {
    return next(
      new AppError(
        403,
        'ROLE_ASSIGNMENT_FORBIDDEN',
        'Pengaturan role melalui pendaftaran publik tidak diizinkan.'
      )
    );
  }
  return next();
}
