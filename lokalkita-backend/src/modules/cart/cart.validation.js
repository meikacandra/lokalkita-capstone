import { z } from 'zod';
import { formatZodDetails } from '../../middlewares/validate.js';
import { AppError } from '../../utils/app_error.js';
import { uuidStringSchema } from '../../utils/constants.js';

const MAX_CART_ITEMS = 50;
const MIN_QUANTITY = 1;
const MAX_QUANTITY = 99;
const MIN_PRICE = 1;
const MAX_PRICE = 100000000;

const ALLOWED_ROOT_KEYS = new Set(['merchantId', 'items']);
const ALLOWED_ITEM_KEYS = new Set(['productId', 'quantity', 'displayedUnitPrice']);

export const cartItemSchema = z
  .object({
    productId: uuidStringSchema.transform((val) => val.toLowerCase()),
    quantity: z
      .number({ error: 'Jumlah item harus berupa bilangan bulat.' })
      .int('Jumlah item harus berupa bilangan bulat.')
      .min(MIN_QUANTITY, `Jumlah item minimal ${MIN_QUANTITY}.`)
      .max(MAX_QUANTITY, `Jumlah item maksimal ${MAX_QUANTITY}.`),
    displayedUnitPrice: z
      .number({ error: 'Harga satuan yang ditampilkan harus berupa bilangan bulat Rupiah.' })
      .int('Harga satuan harus berupa bilangan bulat tanpa desimal.')
      .min(MIN_PRICE, 'Harga satuan minimal Rp1.')
      .max(MAX_PRICE, 'Harga satuan maksimal Rp100.000.000.'),
  })
  .strict();

export const validateCartBodySchema = z
  .object({
    merchantId: uuidStringSchema.transform((val) => val.toLowerCase()),
    items: z
      .array(cartItemSchema, { error: 'Daftar item keranjang wajib berupa array.' })
      .min(1, 'Keranjang tidak boleh kosong.')
      .max(MAX_CART_ITEMS, `Maksimal ${MAX_CART_ITEMS} item unik per validasi UMKM.`),
  })
  .strict();

/**
 * Deterministic request validation middleware following 03_LokalKita_API_Contract.md §14:
 * Precedence: unknown/protected fields -> EMPTY_CART -> DUPLICATE_PRODUCT -> INVALID_QUANTITY -> VALIDATION_ERROR.
 */
export function validateCartRequestMiddleware(req, _res, next) {
  const body = req.body;

  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return next(
      new AppError(400, 'VALIDATION_ERROR', 'Input tidak valid.', [
        {
          field: 'request',
          code: 'INVALID_TYPE',
          message: 'Body permintaan harus berupa objek JSON.',
        },
      ])
    );
  }

  // Reject unknown/protected top-level fields (e.g., total, merchantSubtotal, userId, role)
  const unknownRootKeys = Object.keys(body).filter((key) => !ALLOWED_ROOT_KEYS.has(key));
  if (unknownRootKeys.length > 0) {
    return next(
      new AppError(
        400,
        'VALIDATION_ERROR',
        'Input mengandung field yang tidak diizinkan.',
        unknownRootKeys.map((field) => ({
          field,
          code: 'UNRECOGNIZED_KEY',
          message: `Field "${field}" tidak diizinkan pada permintaan validasi keranjang.`,
        }))
      )
    );
  }

  // 1. EMPTY_CART
  if (Array.isArray(body.items) && body.items.length === 0) {
    return next(
      new AppError(400, 'EMPTY_CART', 'Keranjang belanja tidak boleh kosong.', [
        {
          field: 'items',
          code: 'EMPTY_CART',
          message: 'Tambahkan minimal satu produk sebelum melakukan validasi.',
        },
      ])
    );
  }

  if (Array.isArray(body.items)) {
    // Reject unknown/protected item fields before specific item checks
    for (let i = 0; i < body.items.length; i += 1) {
      const item = body.items[i];
      if (item && typeof item === 'object' && !Array.isArray(item)) {
        const unknownItemKeys = Object.keys(item).filter((key) => !ALLOWED_ITEM_KEYS.has(key));
        if (unknownItemKeys.length > 0) {
          return next(
            new AppError(
              400,
              'VALIDATION_ERROR',
              'Item keranjang mengandung field yang tidak diizinkan.',
              unknownItemKeys.map((key) => ({
                field: `items.${i}.${key}`,
                code: 'UNRECOGNIZED_KEY',
                message: `Field "${key}" tidak diizinkan pada item keranjang.`,
              }))
            )
          );
        }
      }
    }

    // 2. DUPLICATE_PRODUCT
    const seenProductIds = new Set();
    const duplicateDetails = [];
    for (let i = 0; i < body.items.length; i += 1) {
      const rawId = body.items[i]?.productId;
      if (typeof rawId === 'string' && rawId.trim().length > 0) {
        const normalizedId = rawId.trim().toLowerCase();
        if (seenProductIds.has(normalizedId)) {
          duplicateDetails.push({
            field: `items.${i}.productId`,
            code: 'DUPLICATE_PRODUCT',
            message: 'Terdapat produk duplikat dalam satu permintaan validasi.',
          });
        } else {
          seenProductIds.add(normalizedId);
        }
      }
    }
    if (duplicateDetails.length > 0) {
      return next(
        new AppError(
          400,
          'DUPLICATE_PRODUCT',
          'Terdapat produk duplikat dalam satu permintaan validasi keranjang.',
          duplicateDetails
        )
      );
    }

    // 3. INVALID_QUANTITY
    const quantityDetails = [];
    for (let i = 0; i < body.items.length; i += 1) {
      const item = body.items[i];
      if (!item || typeof item !== 'object' || Array.isArray(item)) {
        continue;
      }
      const qty = item.quantity;
      if (
        typeof qty !== 'number' ||
        !Number.isInteger(qty) ||
        qty < MIN_QUANTITY ||
        qty > MAX_QUANTITY
      ) {
        quantityDetails.push({
          field: `items.${i}.quantity`,
          code: 'INVALID_QUANTITY',
          message: `Jumlah item harus berupa bilangan bulat antara ${MIN_QUANTITY} hingga ${MAX_QUANTITY}.`,
        });
      }
    }
    if (quantityDetails.length > 0) {
      return next(
        new AppError(
          400,
          'INVALID_QUANTITY',
          'Jumlah produk tidak valid. Gunakan bilangan bulat antara 1 hingga 99.',
          quantityDetails
        )
      );
    }
  }

  // 4. Full strict Zod validation (UUIDs, max 50 items, displayedUnitPrice 1..100000000)
  const parsed = validateCartBodySchema.safeParse(body);
  if (!parsed.success) {
    return next(
      new AppError(400, 'VALIDATION_ERROR', 'Input tidak valid.', formatZodDetails(parsed.error))
    );
  }

  req.body = parsed.data;
  return next();
}
