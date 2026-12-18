import { AppError } from '../../utils/app_error.js';
import { formatIsoTimestamp, WHATSAPP_CANONICAL_REGEX } from '../../utils/constants.js';

const ELIGIBLE_AVAILABILITY_STATUSES = new Set([
  'READY_STOCK',
  'LIMITED_STOCK',
  'PRE_ORDER',
]);

/**
 * Reads merchant + requested products + categories inside a single
 * REPEATABLE READ READ ONLY PostgreSQL transaction for snapshot consistency
 * and database-enforced read-only guarantee.
 */
async function fetchConsistentCartSnapshot(pool, { merchantId, productIds }) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY');

    const merchantRes = await client.query(
      `
      SELECT id, name, district, whatsapp_number, is_active
      FROM public.umkm
      WHERE id = $1
      `,
      [merchantId]
    );

    const productsRes = await client.query(
      `
      SELECT
        p.id,
        p.umkm_id,
        p.name,
        p.price,
        p.unit,
        p.availability_status,
        p.availability_updated_at,
        p.is_active,
        c.is_active AS category_is_active
      FROM public.products p
      INNER JOIN public.categories c ON c.id = p.category_id
      WHERE p.id = ANY($1::uuid[])
      `,
      [productIds]
    );

    await client.query('COMMIT');

    return {
      merchant: merchantRes.rows[0] || null,
      products: productsRes.rows,
    };
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

/**
 * Factory for Phase 6 server-side Cart & WhatsApp Validation service.
 * Strictly read-only: never creates orders, payments, cart persistence, or stock reservations.
 */
export function createCartService({ pool, cartStore = null }) {
  const loadSnapshot =
    cartStore?.fetchCartSnapshot ||
    (({ merchantId, productIds }) => fetchConsistentCartSnapshot(pool, { merchantId, productIds }));

  return {
    async validateCart({ merchantId, items }) {
      const productIds = items.map((item) => item.productId);
      const { merchant, products } = await loadSnapshot({ merchantId, productIds });

      // Step 3: Merchant existence & active-state validation
      if (!merchant || !merchant.is_active) {
        throw new AppError(
          409,
          'MERCHANT_UNAVAILABLE',
          'UMKM tidak ditemukan atau sedang tidak aktif.'
        );
      }

      // Step 4: Canonical WhatsApp contact validation (format check only; does not prove ownership)
      const whatsappNumber =
        typeof merchant.whatsapp_number === 'string' ? merchant.whatsapp_number.trim() : '';
      if (!WHATSAPP_CANONICAL_REGEX.test(whatsappNumber)) {
        throw new AppError(
          409,
          'INVALID_MERCHANT_CONTACT',
          'Nomor WhatsApp UMKM tidak valid atau belum tersedia.'
        );
      }

      // Step 5 & 6: Product existence, merchant ownership, active state, category active state, availability
      const productsById = new Map();
      for (const product of products) {
        productsById.set(String(product.id).toLowerCase(), product);
      }

      const itemIssues = [];
      let hasOwnershipMismatch = false;

      for (const requested of items) {
        const product = productsById.get(requested.productId);
        if (!product) {
          itemIssues.push({
            productId: requested.productId,
            reason: 'PRODUCT_UNAVAILABLE',
            message: 'Produk tidak ditemukan.',
          });
          continue;
        }

        if (String(product.umkm_id).toLowerCase() !== merchantId) {
          hasOwnershipMismatch = true;
          itemIssues.push({
            productId: product.id,
            productName: product.name,
            reason: 'PRODUCT_MERCHANT_MISMATCH',
            message: 'Produk bukan milik UMKM yang dipilih.',
          });
          continue;
        }

        if (!product.is_active) {
          itemIssues.push({
            productId: product.id,
            productName: product.name,
            reason: 'PRODUCT_UNAVAILABLE',
            message: 'Produk sedang tidak aktif dan tidak dapat dipesan.',
          });
          continue;
        }

        if (!product.category_is_active) {
          itemIssues.push({
            productId: product.id,
            productName: product.name,
            reason: 'PRODUCT_UNAVAILABLE',
            message: 'Kategori produk sedang tidak aktif dan tidak dapat dipesan.',
          });
          continue;
        }

        if (!ELIGIBLE_AVAILABILITY_STATUSES.has(product.availability_status)) {
          itemIssues.push({
            productId: product.id,
            productName: product.name,
            reason: 'PRODUCT_UNAVAILABLE',
            availabilityStatus: product.availability_status,
            message: 'Produk sedang habis dan tidak dapat dipesan.',
          });
        }
      }

      if (itemIssues.length > 0) {
        if (hasOwnershipMismatch) {
          throw new AppError(
            409,
            'PRODUCT_MERCHANT_MISMATCH',
            'Satu atau lebih produk di keranjang bukan milik UMKM yang dipilih.',
            itemIssues
          );
        }
        throw new AppError(
          409,
          'PRODUCT_UNAVAILABLE',
          'Satu atau lebih produk di keranjang tidak tersedia untuk dipesan.',
          itemIssues
        );
      }

      // Step 7 & 8: Server-side authoritative price comparison & safe integer subtotal calculation
      const verifiedItems = [];
      const priceChanges = [];
      let merchantSubtotal = 0;

      for (const requested of items) {
        const product = productsById.get(requested.productId);
        const currentUnitPrice = Number(product.price);
        if (!Number.isSafeInteger(currentUnitPrice) || currentUnitPrice <= 0) {
          throw new AppError(
            500,
            'INTERNAL_ERROR',
            'Data harga produk pada server tidak valid.'
          );
        }

        const lineSubtotal = currentUnitPrice * requested.quantity;
        if (!Number.isSafeInteger(lineSubtotal)) {
          throw new AppError(
            400,
            'VALIDATION_ERROR',
            'Perhitungan subtotal melebihi batas bilangan aman.'
          );
        }

        const nextMerchantSubtotal = merchantSubtotal + lineSubtotal;
        if (!Number.isSafeInteger(nextMerchantSubtotal)) {
          throw new AppError(
            400,
            'VALIDATION_ERROR',
            'Perhitungan total UMKM melebihi batas bilangan aman.'
          );
        }
        merchantSubtotal = nextMerchantSubtotal;

        if (requested.displayedUnitPrice !== currentUnitPrice) {
          priceChanges.push({
            productId: product.id,
            productName: product.name,
            reason: 'PRICE_CHANGED',
            displayedUnitPrice: requested.displayedUnitPrice,
            currentUnitPrice,
            quantity: requested.quantity,
            updatedLineSubtotal: lineSubtotal,
          });
        }

        verifiedItems.push({
          productId: product.id,
          name: product.name,
          quantity: requested.quantity,
          unit: product.unit,
          unitPrice: currentUnitPrice,
          lineSubtotal,
          availabilityStatus: product.availability_status,
          availabilityUpdatedAt: formatIsoTimestamp(product.availability_updated_at),
        });
      }

      if (priceChanges.length > 0) {
        throw new AppError(
          409,
          'PRICE_CHANGED',
          'Harga beberapa produk telah diperbarui. Mohon konfirmasi harga terbaru sebelum melanjutkan ke WhatsApp.',
          priceChanges,
          {
            updatedSummary: {
              merchantId: merchant.id,
              merchantSubtotal,
            },
          }
        );
      }

      // Step 9: Verified read-only snapshot response
      return {
        validatedAt: new Date().toISOString(),
        merchant: {
          id: merchant.id,
          name: merchant.name,
          district: merchant.district,
          whatsappNumber,
        },
        items: verifiedItems,
        merchantSubtotal,
      };
    },
  };
}
