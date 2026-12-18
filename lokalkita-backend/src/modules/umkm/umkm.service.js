import { AppError } from '../../utils/app_error.js';
import {
  buildPaginationMeta,
  deriveMerchantInitials,
  escapeLikePattern,
} from '../../utils/constants.js';
import { formatPublicCatalogProduct } from '../discovery/discovery.service.js';

function formatPublicUmkm(row) {
  return {
    id: row.id,
    name: row.name,
    initials: deriveMerchantInitials(row.name, row.initials),
    story: row.story,
    district: row.district,
    address: row.address,
    whatsappNumber: row.whatsapp_number,
    logoUrl: row.logo_url ?? null,
    activeProductCount: Number(row.active_product_count) || 0,
  };
}

/**
 * Factory for Phase 5C UMKM Discovery & Profile service.
 * Only exposes active UMKM and their active products belonging to active categories.
 */
export function createUmkmService({ pool }) {
  return {
    async listUmkm({ search, district, page, limit }) {
      const conditions = ['u.is_active = TRUE'];
      const params = [];

      if (search) {
        params.push(`%${escapeLikePattern(search)}%`);
        conditions.push(`u.name ILIKE $${params.length} ESCAPE '\\'`);
      }
      if (district) {
        params.push(district);
        conditions.push(`u.district = $${params.length}`);
      }

      const whereClause = `WHERE ${conditions.join(' AND ')}`;

      const countRes = await pool.query(
        `SELECT COUNT(*)::int AS total FROM public.umkm u ${whereClause}`,
        params
      );
      const total = countRes.rows[0]?.total ?? 0;

      const offset = (page - 1) * limit;
      const listRes = await pool.query(
        `
        SELECT
          u.id,
          u.name,
          u.initials,
          u.story,
          u.district,
          u.address,
          u.whatsapp_number,
          u.logo_url,
          COUNT(p.id) FILTER (WHERE p.is_active = TRUE AND c.is_active = TRUE)::int AS active_product_count
        FROM public.umkm u
        LEFT JOIN public.products p ON p.umkm_id = u.id
        LEFT JOIN public.categories c ON c.id = p.category_id
        ${whereClause}
        GROUP BY u.id
        ORDER BY u.name ASC, u.id ASC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}
        `,
        [...params, limit, offset]
      );

      return {
        items: listRes.rows.map(formatPublicUmkm),
        meta: buildPaginationMeta({ page, limit, total }),
      };
    },

    async getUmkmById(id) {
      const result = await pool.query(
        `
        SELECT
          u.id,
          u.name,
          u.initials,
          u.story,
          u.district,
          u.address,
          u.whatsapp_number,
          u.logo_url,
          COUNT(p.id) FILTER (WHERE p.is_active = TRUE AND c.is_active = TRUE)::int AS active_product_count
        FROM public.umkm u
        LEFT JOIN public.products p ON p.umkm_id = u.id
        LEFT JOIN public.categories c ON c.id = p.category_id
        WHERE u.id = $1 AND u.is_active = TRUE
        GROUP BY u.id
        `,
        [id]
      );

      if (result.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
      }

      return formatPublicUmkm(result.rows[0]);
    },

    async listUmkmProducts(id, { page, limit }) {
      const umkmRes = await pool.query(
        'SELECT id FROM public.umkm WHERE id = $1 AND is_active = TRUE',
        [id]
      );
      if (umkmRes.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
      }

      const countRes = await pool.query(
        `
        SELECT COUNT(*)::int AS total
        FROM public.products p
        INNER JOIN public.categories c ON c.id = p.category_id
        WHERE p.umkm_id = $1
          AND p.is_active = TRUE
          AND c.is_active = TRUE
        `,
        [id]
      );
      const total = countRes.rows[0]?.total ?? 0;

      const offset = (page - 1) * limit;
      const listRes = await pool.query(
        `
        SELECT
          p.id,
          p.name,
          p.description,
          p.price,
          p.unit,
          p.image_url,
          p.availability_status,
          p.availability_updated_at,
          p.category_id,
          c.name AS category_name,
          p.umkm_id,
          u.name AS umkm_name,
          u.initials AS umkm_initials,
          u.district AS umkm_district
        FROM public.products p
        INNER JOIN public.umkm u ON u.id = p.umkm_id
        INNER JOIN public.categories c ON c.id = p.category_id
        WHERE p.umkm_id = $1
          AND u.is_active = TRUE
          AND p.is_active = TRUE
          AND c.is_active = TRUE
        ORDER BY p.created_at DESC, p.id ASC
        LIMIT $2 OFFSET $3
        `,
        [id, limit, offset]
      );

      return {
        items: listRes.rows.map(formatPublicCatalogProduct),
        meta: buildPaginationMeta({ page, limit, total }),
      };
    },
  };
}
