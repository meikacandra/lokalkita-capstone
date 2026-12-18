import { z } from 'zod';
import {
  createQueryBooleanSchema,
  createQueryIntSchema,
  optionalSearchQuerySchema,
  padangDistrictSchema,
  uuidStringSchema,
} from '../../utils/constants.js';

export const homeQuerySchema = z
  .object({
    featuredLimit: createQueryIntSchema({
      min: 1,
      max: 20,
      defaultValue: 6,
      fieldLabel: 'featuredLimit',
    }),
  })
  .strict();

export const listProductsQuerySchema = z
  .object({
    search: optionalSearchQuerySchema,
    district: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(padangDistrictSchema.optional()),
    categoryId: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(uuidStringSchema.optional()),
    page: createQueryIntSchema({ min: 1, max: 100000, defaultValue: 1, fieldLabel: 'page' }),
    limit: createQueryIntSchema({ min: 1, max: 100, defaultValue: 20, fieldLabel: 'limit' }),
  })
  .strict();

export const listDistrictsQuerySchema = z
  .object({
    onlyWithProducts: createQueryBooleanSchema({
      defaultValue: false,
      fieldLabel: 'onlyWithProducts',
    }),
  })
  .strict();
