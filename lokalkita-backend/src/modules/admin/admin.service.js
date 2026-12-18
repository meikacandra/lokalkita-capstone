import { AppError } from '../../utils/app_error.js';
import {
  buildPaginationMeta,
  deriveMerchantInitials,
  escapeLikePattern,
  formatIsoTimestamp,
} from '../../utils/constants.js';

function formatAdminUmkmBase(row) {
  return {
    id: row.id,
    name: row.name,
    initials: deriveMerchantInitials(row.name, row.initials),
    story: row.story,
    district: row.district,
    address: row.address,
    whatsappNumber: row.whatsapp_number,
    logoUrl: row.logo_url ?? null,
    isActive: Boolean(row.is_active),
    createdAt: formatIsoTimestamp(row.created_at),
    updatedAt: formatIsoTimestamp(row.updated_at),
  };
}

function formatAdminUmkmListItem(row) {
  return {
    id: row.id,
    name: row.name,
    initials: deriveMerchantInitials(row.name, row.initials),
    story: row.story,
    district: row.district,
    address: row.address,
    whatsappNumber: row.whatsapp_number,
    logoUrl: row.logo_url ?? null,
    isActive: Boolean(row.is_active),
    productCount: Number(row.product_count) || 0,
    createdAt: formatIsoTimestamp(row.created_at),
    updatedAt: formatIsoTimestamp(row.updated_at),
  };
}

function formatAdminUmkmDetail(row) {
  return {
    id: row.id,
    name: row.name,
    initials: deriveMerchantInitials(row.name, row.initials),
    story: row.story,
    district: row.district,
    address: row.address,
    whatsappNumber: row.whatsapp_number,
    logoUrl: row.logo_url ?? null,
    isActive: Boolean(row.is_active),
    productCount: Number(row.product_count) || 0,
    activeProductCount: Number(row.active_product_count) || 0,
    createdAt: formatIsoTimestamp(row.created_at),
    updatedAt: formatIsoTimestamp(row.updated_at),
  };
}

function formatAdminProduct(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    price: Number(row.price),
    unit: row.unit,
    imageUrl: row.image_url ?? null,
    availabilityStatus: row.availability_status,
    availabilityUpdatedAt: formatIsoTimestamp(row.availability_updated_at),
    isActive: Boolean(row.is_active),
    category: {
      id: row.category_id,
      name: row.category_name,
      isActive: Boolean(row.category_is_active),
    },
    merchant: {
      id: row.umkm_id,
      name: row.umkm_name,
      district: row.umkm_district,
      isActive: Boolean(row.umkm_is_active),
    },
    createdAt: formatIsoTimestamp(row.created_at),
    updatedAt: formatIsoTimestamp(row.updated_at),
  };
}

const ADMIN_PRODUCT_SELECT = `
  SELECT
    p.id,
    p.name,
    p.description,
    p.price,
    p.unit,
    p.image_url,
    p.availability_status,
    p.availability_updated_at,
    p.is_active,
    p.created_at,
    p.updated_at,
    p.category_id,
    c.name AS category_name,
    c.is_active AS category_is_active,
    p.umkm_id,
    u.name AS umkm_name,
    u.district AS umkm_district,
    u.is_active AS umkm_is_active
  FROM public.products p
  INNER JOIN public.umkm u ON u.id = p.umkm_id
  INNER JOIN public.categories c ON c.id = p.category_id
`;

/**
 * Factory for Phase 5A Admin UMKM & Product management service.
 * Uses parameterized SQL queries against the restricted runtime pg.Pool.
 */
export function createAdminService({ pool }) {
  async function getAdminProductRowById(productId) {
    const result = await pool.query(`${ADMIN_PRODUCT_SELECT} WHERE p.id = $1`, [productId]);
    return result.rows[0] || null;
  }

  return {
    async listUmkm({ search, district, isActive, page, limit }) {
      const conditions = [];
      const params = [];

      if (search) {
        params.push(`%${escapeLikePattern(search)}%`);
        conditions.push(`u.name ILIKE $${params.length} ESCAPE '\\'`);
      }
      if (district) {
        params.push(district);
        conditions.push(`u.district = $${params.length}`);
      }
      if (typeof isActive === 'boolean') {
        params.push(isActive);
        conditions.push(`u.is_active = $${params.length}`);
      }

      const whereClause = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
      const countResult = await pool.query(
        `SELECT COUNT(*)::int AS total FROM public.umkm u ${whereClause}`,
        params
      );
      const total = countResult.rows[0]?.total ?? 0;

      const offset = (page - 1) * limit;
      const listParams = [...params, limit, offset];
      const listResult = await pool.query(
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
          u.is_active,
          u.created_at,
          u.updated_at,
          COUNT(p.id)::int AS product_count
        FROM public.umkm u
        LEFT JOIN public.products p ON p.umkm_id = u.id
        ${whereClause}
        GROUP BY u.id
        ORDER BY u.created_at DESC, u.id ASC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}
        `,
        listParams
      );

      return {
        items: listResult.rows.map(formatAdminUmkmListItem),
        meta: buildPaginationMeta({ page, limit, total }),
      };
    },

    async createUmkm({ name, initials, story, district, address, whatsappNumber, logoUrl, isActive }) {
      const result = await pool.query(
        `
        INSERT INTO public.umkm (
          name, initials, story, district, address, whatsapp_number, logo_url, is_active
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        RETURNING
          id, name, initials, story, district, address, whatsapp_number, logo_url,
          is_active, created_at, updated_at
        `,
        [name, initials, story, district, address, whatsappNumber, logoUrl, isActive]
      );

      return formatAdminUmkmBase(result.rows[0]);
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
          u.is_active,
          u.created_at,
          u.updated_at,
          COUNT(p.id)::int AS product_count,
          COUNT(p.id) FILTER (WHERE p.is_active = TRUE AND c.is_active = TRUE)::int AS active_product_count
        FROM public.umkm u
        LEFT JOIN public.products p ON p.umkm_id = u.id
        LEFT JOIN public.categories c ON c.id = p.category_id
        WHERE u.id = $1
        GROUP BY u.id
        `,
        [id]
      );

      if (result.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
      }

      return formatAdminUmkmDetail(result.rows[0]);
    },

    async updateUmkm(id, patch) {
      const columnMap = {
        name: 'name',
        initials: 'initials',
        story: 'story',
        district: 'district',
        address: 'address',
        whatsappNumber: 'whatsapp_number',
        logoUrl: 'logo_url',
        isActive: 'is_active',
      };

      const setClauses = [];
      const params = [];

      for (const [key, column] of Object.entries(columnMap)) {
        if (Object.prototype.hasOwnProperty.call(patch, key)) {
          params.push(patch[key]);
          setClauses.push(`${column} = $${params.length}`);
        }
      }

      params.push(id);
      const result = await pool.query(
        `
        UPDATE public.umkm
        SET ${setClauses.join(', ')}
        WHERE id = $${params.length}
        RETURNING
          id, name, initials, story, district, address, whatsapp_number, logo_url,
          is_active, created_at, updated_at
        `,
        params
      );

      if (result.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
      }

      return formatAdminUmkmBase(result.rows[0]);
    },

    async listProducts({
      search,
      umkmId,
      categoryId,
      district,
      availabilityStatus,
      isActive,
      page,
      limit,
    }) {
      const conditions = [];
      const params = [];

      if (search) {
        params.push(`%${escapeLikePattern(search)}%`);
        conditions.push(
          `(p.name ILIKE $${params.length} ESCAPE '\\' OR u.name ILIKE $${params.length} ESCAPE '\\')`
        );
      }
      if (umkmId) {
        params.push(umkmId);
        conditions.push(`p.umkm_id = $${params.length}`);
      }
      if (categoryId) {
        params.push(categoryId);
        conditions.push(`p.category_id = $${params.length}`);
      }
      if (district) {
        params.push(district);
        conditions.push(`u.district = $${params.length}`);
      }
      if (availabilityStatus) {
        params.push(availabilityStatus);
        conditions.push(`p.availability_status = $${params.length}`);
      }
      if (typeof isActive === 'boolean') {
        params.push(isActive);
        conditions.push(`p.is_active = $${params.length}`);
      }

      const whereClause = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
      const countResult = await pool.query(
        `
        SELECT COUNT(*)::int AS total
        FROM public.products p
        INNER JOIN public.umkm u ON u.id = p.umkm_id
        INNER JOIN public.categories c ON c.id = p.category_id
        ${whereClause}
        `,
        params
      );
      const total = countResult.rows[0]?.total ?? 0;

      const offset = (page - 1) * limit;
      const listResult = await pool.query(
        `
        ${ADMIN_PRODUCT_SELECT}
        ${whereClause}
        ORDER BY p.created_at DESC, p.id ASC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}
        `,
        [...params, limit, offset]
      );

      return {
        items: listResult.rows.map(formatAdminProduct),
        meta: buildPaginationMeta({ page, limit, total }),
      };
    },

    async createProduct({
      umkmId,
      categoryId,
      name,
      description,
      price,
      unit,
      imageUrl,
      availabilityStatus,
      isActive,
    }) {
      const umkmRes = await pool.query(
        'SELECT id, is_active FROM public.umkm WHERE id = $1',
        [umkmId]
      );
      if (umkmRes.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'UMKM tidak ditemukan.');
      }
      if (!umkmRes.rows[0].is_active) {
        throw new AppError(
          422,
          'INACTIVE_REFERENCE',
          'Produk baru tidak dapat ditautkan ke UMKM yang berstatus nonaktif.'
        );
      }

      const catRes = await pool.query(
        'SELECT id, is_active FROM public.categories WHERE id = $1',
        [categoryId]
      );
      if (catRes.rows.length === 0) {
        throw new AppError(404, 'NOT_FOUND', 'Kategori tidak ditemukan.');
      }
      if (!catRes.rows[0].is_active) {
        throw new AppError(
          422,
          'INACTIVE_REFERENCE',
          'Produk baru tidak dapat ditautkan ke kategori yang berstatus nonaktif.'
        );
      }

      const insertRes = await pool.query(
        `
        INSERT INTO public.products (
          umkm_id, category_id, name, description, price, unit,
          image_url, availability_status, availability_updated_at, is_active
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW(), $9)
        RETURNING id
        `,
        [
          umkmId,
          categoryId,
          name,
          description,
          price,
          unit,
          imageUrl,
          availabilityStatus,
          isActive,
        ]
      );

      const createdRow = await getAdminProductRowById(insertRes.rows[0].id);
      return formatAdminProduct(createdRow);
    },

    async getProductById(id) {
      const row = await getAdminProductRowById(id);
      if (!row) {
        throw new AppError(404, 'NOT_FOUND', 'Produk tidak ditemukan.');
      }
      return formatAdminProduct(row);
    },

    async updateProduct(id, patch) {
      const existing = await getAdminProductRowById(id);
      if (!existing) {
        throw new AppError(404, 'NOT_FOUND', 'Produk tidak ditemukan.');
      }

      let targetCategoryActive = Boolean(existing.category_is_active);
      if (Object.prototype.hasOwnProperty.call(patch, 'categoryId')) {
        const catRes = await pool.query(
          'SELECT id, is_active FROM public.categories WHERE id = $1',
          [patch.categoryId]
        );
        if (catRes.rows.length === 0) {
          throw new AppError(404, 'NOT_FOUND', 'Kategori tidak ditemukan.');
        }
        if (!catRes.rows[0].is_active) {
          throw new AppError(
            422,
            'INACTIVE_REFERENCE',
            'Produk tidak dapat dipindahkan ke kategori yang berstatus nonaktif.'
          );
        }
        targetCategoryActive = true;
      }

      if (patch.isActive === true) {
        if (!existing.umkm_is_active || !targetCategoryActive) {
          throw new AppError(
            422,
            'INACTIVE_REFERENCE',
            'Aktifkan UMKM dan kategori terkait terlebih dahulu sebelum mengaktifkan produk.'
          );
        }
      }

      const columnMap = {
        categoryId: 'category_id',
        name: 'name',
        description: 'description',
        price: 'price',
        unit: 'unit',
        imageUrl: 'image_url',
        availabilityStatus: 'availability_status',
        isActive: 'is_active',
      };

      const setClauses = [];
      const params = [];

      for (const [key, column] of Object.entries(columnMap)) {
        if (Object.prototype.hasOwnProperty.call(patch, key)) {
          params.push(patch[key]);
          setClauses.push(`${column} = $${params.length}`);
        }
      }

      // Explicitly update availability_updated_at when status changes OR admin confirms availability
      const statusChanged =
        Object.prototype.hasOwnProperty.call(patch, 'availabilityStatus') &&
        patch.availabilityStatus !== existing.availability_status;

      if (statusChanged || patch.confirmAvailability === true) {
        setClauses.push('availability_updated_at = NOW()');
      }

      // If only confirmAvailability: false was passed without any other field, return current state cleanly
      if (setClauses.length === 0) {
        return formatAdminProduct(existing);
      }

      params.push(id);
      await pool.query(
        `
        UPDATE public.products
        SET ${setClauses.join(', ')}
        WHERE id = $${params.length}
        `,
        params
      );

      const updatedRow = await getAdminProductRowById(id);
      return formatAdminProduct(updatedRow);
    },
  };
}
