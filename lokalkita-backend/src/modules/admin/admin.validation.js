import { z } from 'zod';
import {
  availabilityStatusSchema,
  createQueryBooleanSchema,
  createQueryIntSchema,
  nullableHttpUrlSchema,
  optionalSearchQuerySchema,
  padangDistrictSchema,
  uuidStringSchema,
  whatsappNumberSchema,
} from '../../utils/constants.js';

const nullableInitialsSchema = z.union([
  z.null(),
  z
    .string()
    .trim()
    .min(1, 'Inisial minimal 1 karakter.')
    .max(4, 'Inisial maksimal 4 karakter.')
    .transform((val) => val.toUpperCase()),
]);

export const adminListUmkmQuerySchema = z
  .object({
    search: optionalSearchQuerySchema,
    district: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(padangDistrictSchema.optional()),
    isActive: createQueryBooleanSchema({ defaultValue: undefined, fieldLabel: 'isActive' }),
    page: createQueryIntSchema({ min: 1, max: 100000, defaultValue: 1, fieldLabel: 'page' }),
    limit: createQueryIntSchema({ min: 1, max: 100, defaultValue: 20, fieldLabel: 'limit' }),
  })
  .strict();

export const adminCreateUmkmBodySchema = z
  .object({
    name: z
      .string({ error: 'Nama UMKM wajib diisi.' })
      .trim()
      .min(2, 'Nama UMKM minimal 2 karakter.')
      .max(150, 'Nama UMKM maksimal 150 karakter.'),
    initials: nullableInitialsSchema.optional().default(null),
    story: z
      .string({ error: 'Cerita usaha wajib diisi.' })
      .trim()
      .min(1, 'Cerita usaha wajib diisi.')
      .max(2000, 'Cerita usaha maksimal 2000 karakter.'),
    district: z
      .string({ error: 'Kecamatan wajib diisi.' })
      .trim()
      .pipe(padangDistrictSchema),
    address: z
      .string({ error: 'Alamat usaha wajib diisi.' })
      .trim()
      .min(5, 'Alamat usaha minimal 5 karakter.')
      .max(500, 'Alamat usaha maksimal 500 karakter.'),
    whatsappNumber: whatsappNumberSchema,
    logoUrl: nullableHttpUrlSchema.optional().default(null),
    isActive: z.boolean({ error: 'isActive harus berupa boolean.' }).optional().default(true),
  })
  .strict();

export const adminUpdateUmkmBodySchema = z
  .object({
    name: z
      .string()
      .trim()
      .min(2, 'Nama UMKM minimal 2 karakter.')
      .max(150, 'Nama UMKM maksimal 150 karakter.')
      .optional(),
    initials: nullableInitialsSchema.optional(),
    story: z
      .string()
      .trim()
      .min(1, 'Cerita usaha wajib diisi.')
      .max(2000, 'Cerita usaha maksimal 2000 karakter.')
      .optional(),
    district: z.string().trim().pipe(padangDistrictSchema).optional(),
    address: z
      .string()
      .trim()
      .min(5, 'Alamat usaha minimal 5 karakter.')
      .max(500, 'Alamat usaha maksimal 500 karakter.')
      .optional(),
    whatsappNumber: whatsappNumberSchema.optional(),
    logoUrl: nullableHttpUrlSchema.optional(),
    isActive: z.boolean({ error: 'isActive harus berupa boolean.' }).optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'Minimal satu field harus dikirim untuk memperbarui UMKM.',
  });

export const adminListProductsQuerySchema = z
  .object({
    search: optionalSearchQuerySchema,
    umkmId: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(uuidStringSchema.optional()),
    categoryId: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(uuidStringSchema.optional()),
    district: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(padangDistrictSchema.optional()),
    availabilityStatus: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(availabilityStatusSchema.optional()),
    isActive: createQueryBooleanSchema({ defaultValue: undefined, fieldLabel: 'isActive' }),
    page: createQueryIntSchema({ min: 1, max: 100000, defaultValue: 1, fieldLabel: 'page' }),
    limit: createQueryIntSchema({ min: 1, max: 100, defaultValue: 20, fieldLabel: 'limit' }),
  })
  .strict();

export const adminCreateProductBodySchema = z
  .object({
    umkmId: uuidStringSchema,
    categoryId: uuidStringSchema,
    name: z
      .string({ error: 'Nama produk wajib diisi.' })
      .trim()
      .min(2, 'Nama produk minimal 2 karakter.')
      .max(160, 'Nama produk maksimal 160 karakter.'),
    description: z
      .string({ error: 'Deskripsi produk wajib diisi.' })
      .trim()
      .min(1, 'Deskripsi produk wajib diisi.')
      .max(2000, 'Deskripsi produk maksimal 2000 karakter.'),
    price: z
      .number({ error: 'Harga produk wajib berupa bilangan bulat Rupiah.' })
      .int('Harga produk harus berupa bilangan bulat tanpa desimal.')
      .min(1, 'Harga produk minimal Rp1.')
      .max(100000000, 'Harga produk maksimal Rp100.000.000.'),
    unit: z
      .string()
      .trim()
      .min(1, 'Satuan produk minimal 1 karakter.')
      .max(30, 'Satuan produk maksimal 30 karakter.')
      .optional()
      .default('pcs'),
    imageUrl: nullableHttpUrlSchema.optional().default(null),
    availabilityStatus: availabilityStatusSchema.optional().default('READY_STOCK'),
    isActive: z.boolean({ error: 'isActive harus berupa boolean.' }).optional().default(true),
  })
  .strict();

export const adminUpdateProductBodySchema = z
  .object({
    categoryId: uuidStringSchema.optional(),
    name: z
      .string()
      .trim()
      .min(2, 'Nama produk minimal 2 karakter.')
      .max(160, 'Nama produk maksimal 160 karakter.')
      .optional(),
    description: z
      .string()
      .trim()
      .min(1, 'Deskripsi produk wajib diisi.')
      .max(2000, 'Deskripsi produk maksimal 2000 karakter.')
      .optional(),
    price: z
      .number({ error: 'Harga produk harus berupa bilangan bulat Rupiah.' })
      .int('Harga produk harus berupa bilangan bulat tanpa desimal.')
      .min(1, 'Harga produk minimal Rp1.')
      .max(100000000, 'Harga produk maksimal Rp100.000.000.')
      .optional(),
    unit: z
      .string()
      .trim()
      .min(1, 'Satuan produk minimal 1 karakter.')
      .max(30, 'Satuan produk maksimal 30 karakter.')
      .optional(),
    imageUrl: nullableHttpUrlSchema.optional(),
    availabilityStatus: availabilityStatusSchema.optional(),
    confirmAvailability: z
      .boolean({ error: 'confirmAvailability harus berupa boolean.' })
      .optional(),
    isActive: z.boolean({ error: 'isActive harus berupa boolean.' }).optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'Minimal satu field harus dikirim untuk memperbarui produk.',
  });
