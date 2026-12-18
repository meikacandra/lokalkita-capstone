import { sanitizeErrorMessage } from '../config/db_env.js';
import { withDbClient } from '../config/db_client.js';

// Deterministic development UUIDs (idempotent re-runs via ON CONFLICT DO NOTHING).
// All merchant contacts below are strictly fictional dummy placeholders and MUST NEVER be contacted.
const DEMO_CATEGORIES = [
  { id: '22222222-2222-4222-8222-222222222221', name: 'Makanan' },
  { id: '22222222-2222-4222-8222-222222222222', name: 'Kue & Roti' },
  { id: '22222222-2222-4222-8222-222222222223', name: 'Minuman' },
  { id: '22222222-2222-4222-8222-222222222224', name: 'Oleh-oleh' },
  { id: '22222222-2222-4222-8222-222222222225', name: 'Kerajinan' },
];

const DEMO_UMKM = [
  {
    id: '11111111-1111-4111-8111-111111111111',
    name: 'Dapur Uni Rani',
    initials: 'UR',
    district: 'Pauh',
    address: 'Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang',
    story:
      'Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis, Dapur Uni Rani memanggang brownies cokelat dan bolu pisang raja segar setiap pagi menggunakan bahan pilihan tanpa pengawet untuk mahasiswa dan keluarga sekitar Unand.',
    whatsappNumber: '6281200000001', // Fictional placeholder — DO NOT contact
    logoUrl: null,
  },
  {
    id: '11111111-1111-4111-8111-111111111112',
    name: 'Kopi Ranah Minang',
    initials: 'KR',
    district: 'Padang Barat',
    address: 'Jl. Khatib Sulaiman No. 42, Kec. Padang Barat, Kota Padang',
    story:
      'Kopi Ranah Minang meracik biji kopi arabika dan robusta petani lokal Sumatera Barat bersama gula aren organik menjadi kopi susu botolan siap dinikmati setiap hari.',
    whatsappNumber: '6281200000002', // Fictional placeholder — DO NOT contact
    logoUrl: null,
  },
  {
    id: '11111111-1111-4111-8111-111111111113',
    name: 'Sanjai & Kriya Uni Eli',
    initials: 'UE',
    district: 'Padang Utara',
    address: 'Jl. Prof. Dr. Hamka No. 27, Kec. Padang Utara, Kota Padang',
    story:
      'Usaha keluarga khas Minang yang menghadirkan keripik sanjai balado renyah, oleh-oleh lokal Kota Padang, serta kriya tenun songket buatan perajin setempat.',
    whatsappNumber: '6281200000003', // Fictional placeholder — DO NOT contact
    logoUrl: null,
  },
  {
    id: '11111111-1111-4111-8111-111111111114',
    name: 'Rendang Mak Cik',
    initials: 'RM',
    district: 'Kuranji',
    address: 'Jl. Bypass KM 9 No. 12, Kec. Kuranji, Kota Padang',
    story:
      'Dapur kuliner tradisional Kota Padang yang memasak rendang daging sapi dengan santan segar dan rempah pilihan secara perlahan dalam kemasan siap santap.',
    whatsappNumber: '6281200000004', // Fictional placeholder — DO NOT contact
    logoUrl: null,
  },
];

const DEMO_PRODUCTS = [
  {
    id: '33333333-3333-4333-8333-333333333331',
    umkmId: '11111111-1111-4111-8111-111111111111',
    categoryId: '22222222-2222-4222-8222-222222222222',
    name: 'Brownies Cokelat Panggang',
    description:
      'Brownies panggang cokelat pekat ukuran 20x10 cm dengan taburan almond panggang dan choco chips. Dipanggang setiap pagi tanpa bahan pengawet.',
    price: 45000,
    unit: 'kotak',
    imageUrl: null,
    availabilityStatus: 'READY_STOCK',
  },
  {
    id: '33333333-3333-4333-8333-333333333332',
    umkmId: '11111111-1111-4111-8111-111111111111',
    categoryId: '22222222-2222-4222-8222-222222222222',
    name: 'Bolu Pisang Raja Lembut',
    description:
      'Bolu pisang raja asli yang lembut, harum, dan manis pas. Dipanggang segar setiap pagi, cocok untuk teman minum teh sore maupun hantaran keluarga.',
    price: 35000,
    unit: 'kotak',
    imageUrl: null,
    availabilityStatus: 'LIMITED_STOCK',
  },
  {
    id: '33333333-3333-4333-8333-333333333333',
    umkmId: '11111111-1111-4111-8111-111111111112',
    categoryId: '22222222-2222-4222-8222-222222222223',
    name: 'Kopi Susu Gula Aren Minang',
    description:
      'Perpaduan espresso biji kopi pilihan Sumatera Barat, susu segar creamy, dan gula aren organik asli dalam kemasan botol 250 ml siap minum.',
    price: 22000,
    unit: 'botol',
    imageUrl: null,
    availabilityStatus: 'READY_STOCK',
  },
  {
    id: '33333333-3333-4333-8333-333333333334',
    umkmId: '11111111-1111-4111-8111-111111111113',
    categoryId: '22222222-2222-4222-8222-222222222224',
    name: 'Keripik Sanjai Balado Crisp',
    description:
      'Keripik singkong iris tipis renyah berbalut bumbu cabai merah balado khas Minang kemasan 200 gram. Gurih, pedas manis, dan cocok untuk oleh-oleh.',
    price: 28000,
    unit: 'bungkus',
    imageUrl: null,
    availabilityStatus: 'OUT_OF_STOCK',
  },
  {
    id: '33333333-3333-4333-8333-333333333335',
    umkmId: '11111111-1111-4111-8111-111111111113',
    categoryId: '22222222-2222-4222-8222-222222222225',
    name: 'Totebag Tenun Songket',
    description:
      'Tas kanvas harian beraksen tenun songket motif Minangkabau hasil karya perajin lokal Kota Padang. Dibuat berdasarkan pesanan (pre-order 2-3 hari).',
    price: 65000,
    unit: 'pcs',
    imageUrl: null,
    availabilityStatus: 'PRE_ORDER',
  },
  {
    id: '33333333-3333-4333-8333-333333333336',
    umkmId: '11111111-1111-4111-8111-111111111114',
    categoryId: '22222222-2222-4222-8222-222222222221',
    name: 'Rendang Daging Sapi 250g',
    description:
      'Rendang daging sapi empuk dimasak perlahan dengan santan kelapa segar dan rempah khas Minang dalam kemasan vakum 250 gram.',
    price: 85000,
    unit: 'bungkus',
    imageUrl: null,
    availabilityStatus: 'READY_STOCK',
  },
];

async function main() {
  const nodeEnv = (process.env.NODE_ENV || 'development').trim().toLowerCase();
  if (nodeEnv === 'production') {
    throw new Error(
      'Development seed data dilarang dijalankan ketika NODE_ENV=production.'
    );
  }

  console.log('=== LokalKita Development Seed Data (Sanitized Fictional Data) ===');

  await withDbClient({ role: 'migration' }, async (client) => {
    await client.query('BEGIN');
    try {
      let categoriesInserted = 0;
      for (const cat of DEMO_CATEGORIES) {
        const res = await client.query(
          `
          INSERT INTO public.categories (id, name, is_active)
          VALUES ($1, $2, TRUE)
          ON CONFLICT DO NOTHING
          `,
          [cat.id, cat.name]
        );
        categoriesInserted += res.rowCount;
      }

      let umkmInserted = 0;
      for (const u of DEMO_UMKM) {
        const res = await client.query(
          `
          INSERT INTO public.umkm (
            id, name, initials, story, district, address, whatsapp_number, logo_url, is_active
          )
          VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE)
          ON CONFLICT (id) DO NOTHING
          `,
          [
            u.id,
            u.name,
            u.initials,
            u.story,
            u.district,
            u.address,
            u.whatsappNumber,
            u.logoUrl,
          ]
        );
        umkmInserted += res.rowCount;
      }

      let productsInserted = 0;
      for (const p of DEMO_PRODUCTS) {
        const res = await client.query(
          `
          INSERT INTO public.products (
            id, umkm_id, category_id, name, description, price, unit, image_url, availability_status, is_active
          )
          VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, TRUE)
          ON CONFLICT (id) DO NOTHING
          `,
          [
            p.id,
            p.umkmId,
            p.categoryId,
            p.name,
            p.description,
            p.price,
            p.unit,
            p.imageUrl,
            p.availabilityStatus,
          ]
        );
        productsInserted += res.rowCount;
      }

      await client.query('COMMIT');

      const countsRes = await client.query(`
        SELECT
          (SELECT COUNT(*)::int FROM public.categories) AS categories_total,
          (SELECT COUNT(*)::int FROM public.umkm) AS umkm_total,
          (SELECT COUNT(*)::int FROM public.products) AS products_total
      `);
      const totals = countsRes.rows[0];

      console.log(`Categories : +${categoriesInserted} baru (total: ${totals.categories_total})`);
      console.log(`UMKM       : +${umkmInserted} baru (total: ${totals.umkm_total})`);
      console.log(`Products   : +${productsInserted} baru (total: ${totals.products_total})`);
      console.log('\nCatatan: Kontak UMKM pada seed ini adalah nomor dummy fiktif dan tidak boleh dihubungi.');
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    }
  });
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
