import { AppError } from '../../utils/app_error.js';
import {
  buildPaginationMeta,
  deriveMerchantInitials,
  escapeLikePattern,
  formatIsoTimestamp,
  PADANG_DISTRICTS,
} from '../../utils/constants.js';

export function formatPublicCatalogProduct(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    price: Number(row.price),
    unit: row.unit,
    imageUrl: row.image_url ?? null,
    availabilityStatus: row.availability_status,
    availabilityUpdatedAt: formatIsoTimestamp(row.availability_updated_at),
    category: {
      id: row.category_id,
      name: row.category_name,
    },
    merchant: {
      id: row.umkm_id,
      name: row.umkm_name,
      initials: deriveMerchantInitials(row.umkm_name, row.umkm_initials),
      district: row.umkm_district,
    },
  };
}

function formatFeaturedProduct(row) {
  return {
    id: row.id,
    name: row.name,
    price: Number(row.price),
    unit: row.unit,
    imageUrl: row.image_url ?? null,
    availabilityStatus: row.availability_status,
    availabilityUpdatedAt: formatIsoTimestamp(row.availability_updated_at),
    category: {
      id: row.category_id,
      name: row.category_name,
    },
    merchant: {
      id: row.umkm_id,
      name: row.umkm_name,
      initials: deriveMerchantInitials(row.umkm_name, row.umkm_initials),
      district: row.umkm_district,
    },
  };
}

function formatPublicProductDetail(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    price: Number(row.price),
    unit: row.unit,
    imageUrl: row.image_url ?? null,
    availabilityStatus: row.availability_status,
    availabilityUpdatedAt: formatIsoTimestamp(row.availability_updated_at),
    category: {
      id: row.category_id,
      name: row.category_name,
    },
    merchant: {
      id: row.umkm_id,
      name: row.umkm_name,
      initials: deriveMerchantInitials(row.umkm_name, row.umkm_initials),
      district: row.umkm_district,
      logoUrl: row.umkm_logo_url ?? null,
    },
  };
}

/**
 * Factory for Phase 5B Homepage, Product Catalog, Categories, and Districts service.
 * Only exposes active products belonging to active UMKM and active categories.
 */
export function createDiscoveryService({ pool }) {
  return {
    async getHome({ featuredLimit }) {
      const [categoriesRes, featuredProductsRes, featuredMerchantRes, featuredDistrictRes] =
        await Promise.all([
          pool.query(`
            SELECT id, name
            FROM public.categories
            WHERE is_active = TRUE
            ORDER BY created_at ASC, name ASC, id ASC
          `),
          pool.query(
            `
            SELECT
              p.id,
              p.name,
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
            WHERE p.is_active = TRUE
              AND u.is_active = TRUE
              AND c.is_active = TRUE
            ORDER BY p.created_at DESC, p.id ASC
            LIMIT $1
            `,
            [featuredLimit]
          ),
          pool.query(`
            SELECT
              u.id,
              u.name,
              u.initials,
              u.district,
              u.logo_url,
              COUNT(p.id)::int AS active_product_count
            FROM public.umkm u
            INNER JOIN public.products p ON p.umkm_id = u.id AND p.is_active = TRUE
            INNER JOIN public.categories c ON c.id = p.category_id AND c.is_active = TRUE
            WHERE u.is_active = TRUE
            GROUP BY u.id
            ORDER BY active_product_count DESC, u.created_at ASC, u.id ASC
            LIMIT 1
          `),
          pool.query(`
            SELECT
              u.district AS name,
              COUNT(DISTINCT u.id)::int AS active_merchant_count,
              COUNT(p.id)::int AS active_product_count
            FROM public.umkm u
            INNER JOIN public.products p ON p.umkm_id = u.id AND p.is_active = TRUE
            INNER JOIN public.categories c ON c.id = p.category_id AND c.is_active = TRUE
            WHERE u.is_active = TRUE
            GROUP BY u.district
            ORDER BY active_product_count DESC, active_merchant_count DESC, u.district ASC
            LIMIT 1
          `),
        ]);

      const merchantRow = featuredMerchantRes.rows[0] || null;
      const districtRow = featuredDistrictRes.rows[0] || null;

      return {
        featuredDistrict: districtRow
          ? {
              name: districtRow.name,
              activeMerchantCount: Number(districtRow.active_merchant_count) || 0,
              activeProductCount: Number(districtRow.active_product_count) || 0,
            }
          : null,
        featuredMerchant: merchantRow
          ? {
              id: merchantRow.id,
              name: merchantRow.name,
              initials: deriveMerchantInitials(merchantRow.name, merchantRow.initials),
              district: merchantRow.district,
              logoUrl: merchantRow.logo_url ?? null,
              activeProductCount: Number(merchantRow.active_product_count) || 0,
            }
          : null,
        categories: categoriesRes.rows.map((row) => ({
          id: row.id,
          name: row.name,
        })),
        featuredProducts: featuredProductsRes.rows.map(formatFeaturedProduct),
      };
    },

    async listProducts({ search, district, categoryId, page, limit }) {
      const conditions = [
        'p.is_active = TRUE',
        'u.is_active = TRUE',
        'c.is_active = TRUE',
      ];
      const params = [];

      if (search) {
        params.push(`%${escapeLikePattern(search)}%`);
        conditions.push(
          `(p.name ILIKE $${params.length} ESCAPE '\\' OR u.name ILIKE $${params.length} ESCAPE '\\')`
        );
      }
      if (district) {
        params.push(district);
        conditions.push(`u.district = $${params.length}`);
      }
      if (categoryId) {
        params.push(categoryId);
        conditions.push(`p.category_id = $${params.length}`);
      }

      const whereClause = `WHERE ${conditions.join(' AND ')}`;

      const countRes = await pool.query(
        `
        SELECT COUNT(*)::int AS total
        FROM public.products p
        INNER JOIN public.umkm u ON u.id = p.umkm_id
        INNER JOIN public.categories c ON c.id = p.category_id
        ${whereClause}
        `,
        params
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
        ${whereClause}
        ORDER BY p.created_at DESC, p.id ASC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}
        `,
        [...params, limit, offset]
      );

      return {
        items: listRes.rows.map(formatPublicCatalogProduct),
        meta: buildPaginationMeta({ page, limit, total }),
      };
    },

    async getProductById(id) {
      const result = await pool.query(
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
          u.district AS umkm_district,
          u.logo_url AS umkm_logo_url
        FROM public.products p
        INNER JOIN public.umkm u ON u.id = p.umkm_id
        INNER JOIN public.categories c ON c.id = p.category_id
        WHERE p.id = $1
          AND p.is_active = TRUE
          AND u.is_active = TRUE
          AND c.is_active = TRUE
        `,
        [id]
      );

      if (result.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'Produk tidak ditemukan.');
      }

      return formatPublicProductDetail(result.rows[0]);
    },

    async listCategories() {
      const result = await pool.query(`
        SELECT
          c.id,
          c.name,
          COUNT(p.id) FILTER (WHERE p.is_active = TRUE AND u.is_active = TRUE)::int AS active_product_count
        FROM public.categories c
        LEFT JOIN public.products p ON p.category_id = c.id
        LEFT JOIN public.umkm u ON u.id = p.umkm_id
        WHERE c.is_active = TRUE
        GROUP BY c.id
        ORDER BY c.created_at ASC, c.name ASC, c.id ASC
      `);

      return result.rows.map((row) => ({
        id: row.id,
        name: row.name,
        activeProductCount: Number(row.active_product_count) || 0,
      }));
    },

    async listDistricts({ onlyWithProducts }) {
      const result = await pool.query(`
        SELECT
          u.district AS name,
          COUNT(DISTINCT u.id)::int AS active_merchant_count,
          COUNT(p.id) FILTER (WHERE p.is_active = TRUE AND c.is_active = TRUE)::int AS active_product_count
        FROM public.umkm u
        LEFT JOIN public.products p ON p.umkm_id = u.id
        LEFT JOIN public.categories c ON c.id = p.category_id
        WHERE u.is_active = TRUE
        GROUP BY u.district
      `);

      const countsByDistrict = new Map();
      for (const row of result.rows) {
        countsByDistrict.set(row.name, {
          activeMerchantCount: Number(row.active_merchant_count) || 0,
          activeProductCount: Number(row.active_product_count) || 0,
        });
      }

      const items = PADANG_DISTRICTS.map((districtName) => {
        const stats = countsByDistrict.get(districtName) || {
          activeMerchantCount: 0,
          activeProductCount: 0,
        };
        return {
          name: districtName,
          activeMerchantCount: stats.activeMerchantCount,
          activeProductCount: stats.activeProductCount,
        };
      });

      if (onlyWithProducts) {
        return items.filter((item) => item.activeProductCount > 0);
      }

      return items;
    },
  };
}
