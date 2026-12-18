import { z } from 'zod';
import {
  createQueryIntSchema,
  optionalSearchQuerySchema,
  padangDistrictSchema,
} from '../../utils/constants.js';

export const listUmkmQuerySchema = z
  .object({
    search: optionalSearchQuerySchema,
    district: z
      .string()
      .optional()
      .transform((val) => (val === undefined || val.trim() === '' ? undefined : val.trim()))
      .pipe(padangDistrictSchema.optional()),
    page: createQueryIntSchema({ min: 1, max: 100000, defaultValue: 1, fieldLabel: 'page' }),
    limit: createQueryIntSchema({ min: 1, max: 100, defaultValue: 20, fieldLabel: 'limit' }),
  })
  .strict();

export const listUmkmProductsQuerySchema = z
  .object({
    page: createQueryIntSchema({ min: 1, max: 100000, defaultValue: 1, fieldLabel: 'page' }),
    limit: createQueryIntSchema({ min: 1, max: 100, defaultValue: 20, fieldLabel: 'limit' }),
  })
  .strict();
