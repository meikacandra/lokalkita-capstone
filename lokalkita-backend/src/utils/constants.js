import { z } from 'zod';
import { AppError } from './app_error.js';

/**
 * Single shared source of truth for the 11 official districts of Kota Padang
 * (plain names without the "Kec." prefix, sorted alphabetically).
 */
export const PADANG_DISTRICTS = Object.freeze([
  'Bungus Teluk Kabung',
  'Koto Tangah',
  'Kuranji',
  'Lubuk Begalung',
  'Lubuk Kilangan',
  'Nanggalo',
  'Padang Barat',
  'Padang Selatan',
  'Padang Timur',
  'Padang Utara',
  'Pauh',
]);

export const AVAILABILITY_STATUSES = Object.freeze([
  'READY_STOCK',
  'LIMITED_STOCK',
  'PRE_ORDER',
  'OUT_OF_STOCK',
]);

export const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export const WHATSAPP_CANONICAL_REGEX = /^62[0-9]{8,13}$/;
const WHATSAPP_LOCAL_ID_REGEX = /^0[0-9]{9,14}$/;

export const padangDistrictSchema = z.enum(PADANG_DISTRICTS, {
  error: 'Kecamatan harus salah satu dari 11 kecamatan resmi Kota Padang tanpa prefiks Kec.',
});

export const availabilityStatusSchema = z.enum(AVAILABILITY_STATUSES, {
  error: 'Status ketersediaan harus READY_STOCK, LIMITED_STOCK, PRE_ORDER, atau OUT_OF_STOCK.',
});

export const uuidStringSchema = z
  .string({ error: 'ID harus berupa string UUID.' })
  .trim()
  .regex(UUID_REGEX, 'Format UUID tidak valid.');

/**
 * Normalizes clean Indonesian mobile/WhatsApp formats ("08..." or "62...") into
 * canonical E.164 digits starting with "62" (10..15 total digits, no "+", spaces, or symbols).
 * Note: Format validation does NOT prove phone number ownership or WhatsApp registration.
 */
export function normalizeWhatsAppNumber(rawValue) {
  if (typeof rawValue !== 'string') {
    return null;
  }
  const trimmed = rawValue.trim();
  if (WHATSAPP_CANONICAL_REGEX.test(trimmed)) {
    return trimmed;
  }
  if (WHATSAPP_LOCAL_ID_REGEX.test(trimmed)) {
    const normalized = `62${trimmed.slice(1)}`;
    if (WHATSAPP_CANONICAL_REGEX.test(normalized)) {
      return normalized;
    }
  }
  return null;
}

export const whatsappNumberSchema = z
  .string({ error: 'Nomor WhatsApp wajib diisi.' })
  .transform((val, ctx) => {
    const normalized = normalizeWhatsAppNumber(val);
    if (!normalized) {
      ctx.addIssue({
        code: 'custom',
        message:
          'Nomor WhatsApp harus terdiri dari 10 hingga 15 digit berawalan 62 (atau format lokal bersih 08...) tanpa spasi, +, atau tanda baca.',
      });
      return z.NEVER;
    }
    return normalized;
  });

/**
 * Validates nullable/optional HTTP(S) image or logo URLs (max 1000 chars).
 * Rejects javascript:, data: (Base64), and malformed URLs.
 */
export const nullableHttpUrlSchema = z
  .union([
    z.null(),
    z
      .string()
      .trim()
      .max(1000, 'URL maksimal 1000 karakter.')
      .superRefine((val, ctx) => {
        if (val.length === 0) {
          ctx.addIssue({
            code: 'custom',
            message: 'Gunakan null jika URL kosong, atau isi URL http:// / https:// yang valid.',
          });
          return;
        }
        let parsed;
        try {
          parsed = new URL(val);
        } catch {
          ctx.addIssue({
            code: 'custom',
            message: 'Format URL tidak valid.',
          });
          return;
        }
        if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
          ctx.addIssue({
            code: 'custom',
            message: 'URL hanya mengizinkan protokol http:// atau https://.',
          });
        }
      }),
  ]);

/**
 * Derives deterministic 1-2 letter uppercase initials when explicit initials are null/empty.
 */
export function deriveMerchantInitials(name, explicitInitials = null) {
  if (typeof explicitInitials === 'string' && explicitInitials.trim().length > 0) {
    return explicitInitials.trim().toUpperCase();
  }
  const words = String(name || '')
    .trim()
    .split(/\s+/)
    .map((word) => word.replace(/[^A-Za-z0-9]/g, ''))
    .filter((word) => word.length > 0);

  if (words.length >= 2) {
    return `${words[0][0]}${words[1][0]}`.toUpperCase();
  }
  if (words.length === 1) {
    return words[0].slice(0, 2).toUpperCase();
  }
  return 'UM';
}

/**
 * Escapes SQL LIKE/ILIKE wildcard characters (%, _, \) for literal search matching.
 */
export function escapeLikePattern(value) {
  return String(value).replace(/[\\%_]/g, '\\$&');
}

export function formatIsoTimestamp(value) {
  if (value instanceof Date) {
    return value.toISOString();
  }
  return value ? new Date(value).toISOString() : null;
}

export function buildPaginationMeta({ page, limit, total }) {
  const numericTotal = Number(total) || 0;
  return {
    page,
    limit,
    total: numericTotal,
    totalPages: numericTotal === 0 ? 0 : Math.ceil(numericTotal / limit),
  };
}

/**
 * Strict integer query param parser (rejects floats, non-digits, negatives, out-of-range).
 */
export function createQueryIntSchema({ min, max, defaultValue, fieldLabel }) {
  return z
    .union([z.string(), z.number()])
    .optional()
    .transform((val, ctx) => {
      if (val === undefined) {
        return defaultValue;
      }
      const str = String(val).trim();
      if (!/^\d+$/.test(str)) {
        ctx.addIssue({
          code: 'custom',
          message: `${fieldLabel} harus berupa bilangan bulat positif.`,
        });
        return z.NEVER;
      }
      const num = Number(str);
      if (!Number.isSafeInteger(num) || num < min || num > max) {
        ctx.addIssue({
          code: 'custom',
          message: `${fieldLabel} harus berada di rentang ${min} hingga ${max}.`,
        });
        return z.NEVER;
      }
      return num;
    });
}

/**
 * Strict boolean query param parser ("true" | "false").
 */
export function createQueryBooleanSchema({ defaultValue = undefined, fieldLabel }) {
  return z
    .string()
    .optional()
    .transform((val, ctx) => {
      if (val === undefined) {
        return defaultValue;
      }
      const normalized = val.trim().toLowerCase();
      if (normalized === 'true') {
        return true;
      }
      if (normalized === 'false') {
        return false;
      }
      ctx.addIssue({
        code: 'custom',
        message: `${fieldLabel} harus bernilai true atau false.`,
      });
      return z.NEVER;
    });
}

/**
 * Optional trimmed search string (max 100 chars; empty after trim becomes undefined).
 */
export const optionalSearchQuerySchema = z
  .string()
  .optional()
  .transform((val, ctx) => {
    if (val === undefined) {
      return undefined;
    }
    const trimmed = val.trim();
    if (trimmed.length === 0) {
      return undefined;
    }
    if (trimmed.length > 100) {
      ctx.addIssue({
        code: 'custom',
        message: 'Kata kunci pencarian maksimal 100 karakter.',
      });
      return z.NEVER;
    }
    return trimmed;
  });

/**
 * Express middleware that validates a route :id param and returns 400 INVALID_UUID on failure.
 */
export function validateUuidParam(paramName = 'id') {
  return (req, _res, next) => {
    const raw = req.params?.[paramName];
    if (typeof raw !== 'string' || !UUID_REGEX.test(raw.trim())) {
      return next(
        new AppError(400, 'INVALID_UUID', `Parameter ${paramName} harus berupa UUID valid.`, [
          {
            field: paramName,
            code: 'INVALID_UUID',
            message: `Format ${paramName} bukan UUID yang valid.`,
          },
        ])
      );
    }
    req.params[paramName] = raw.trim().toLowerCase();
    return next();
  };
}
