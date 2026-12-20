# LokalKita — Post-Release Catalog Enrichment & UX Release v1.0.1 Report

**Release Version:** `1.0.1+2` (`versionName: 1.0.1`, `versionCode: 2`)  
**Application Package ID:** `id.lokalkita.lokal_kita`  
**Date:** 2026-12-20  
**Scope:** Controlled post-release catalog enrichment (all 11 districts of Kota Padang) + Flutter UX & Android branding update (`v1.0.1`).  
**Preserved Historical Baseline:** Phase 0–8E documentation (`lokalkita-backend/docs/00`–`15`), Railway production backend, Supabase PostgreSQL schema, historical `v1.0.0` signed APK, and Git tags (`v1.0.0-capstone-release`, `mobile-demo-v1.0.0`).

---

## 1. Final Production Catalog Distribution

Production catalog enrichment expanded LokalKita across all **11 canonical districts of Kota Padang** while preserving all original baseline records:

| Metric | Baseline (`v1.0.0`) | Added | Final Production (`v1.0.1`) |
| --- | ---: | ---: | ---: |
| Canonical Districts Covered | 4 | +7 | **11 / 11** |
| Active UMKM | 4 | +39 | **43** |
| Active Products | 6 | +39 | **45** |
| Orderable Products (`READY_STOCK` / `LIMITED_STOCK` / `PRE_ORDER`) | 5 | +39 | **44** |
| Out-of-Stock Products (`OUT_OF_STOCK`) | 1 | 0 | **1** |
| Verified HTTPS WebP Product Images (`lokalkita-catalog`) | 6 | +39 | **45 / 45** |
| Product Categories | 5 | 0 | **5** |

### District Breakdown (Verified Against Production PostgreSQL & API)

- **10 districts** with **4 active UMKM** each: Bungus Teluk Kabung (4P/4M), Koto Tangah (4P/4M), Kuranji (4P/4M), Lubuk Begalung (4P/4M), Lubuk Kilangan (4P/4M), Nanggalo (4P/4M), Padang Barat (4P/4M), Padang Selatan (4P/4M), Padang Timur (4P/4M), Padang Utara (5P/4M).
- **1 approved scope exception:** **Pauh** contains **3 active UMKM** and **4 active products** (owner-approved final available-image scope).
- **Original Data Preservation:** All 4 original UMKM (`Dapur Uni Rani`, `Kopi Ranah Minang`, `Sanjai & Kriya Uni Eli`, `Rendang Mak Cik`), all 6 original products, all 5 original categories, all 6 original Supabase Storage image URLs, and all original merchant contacts were preserved with zero modifications.

### Catalog Import & Storage Integration

- All 39 new UMKM and 39 new products were created through authorized official Admin REST API endpoints (`POST /api/v1/admin/umkm`, `POST /api/v1/admin/products`) respecting production rate limits (`100 req / 15 min`), idempotent reconciliation, and zero duplicate creation.
- All 39 new product images (`1024×1024` WebP, stripped EXIF, unique SHA-256 checksums) were uploaded to the existing `lokalkita-catalog` Supabase Storage bucket without modifying Storage RLS policies or existing objects. All 45 public HTTPS image URLs returned `HTTP 200` and decoded cleanly.

---

## 2. Implemented UX & Branding Improvements (`v1.0.1`)

1. **Centered Success Popups (`CenteredSuccessPopup`)**
   - Added `lib/core/widgets/centered_success_popup.dart` to replace bottom add-to-cart SnackBars with a centered rounded white card, green check badge, dimmed backdrop, smooth fade+scale animation, `1.2s` auto-dismiss, re-entrancy guard against duplicate dialogs, and mounted/navigator safety.
   - Applied to `ProductDetailScreen`, `HomeTab` quick-add, and `MerchantProfileScreen` quick-add while preserving error/validation and unrelated SnackBars.
2. **Automatic Return to Catalog (Filter, Search & Scroll Preservation)**
   - Added `ConsumerMainScreen.requestCatalogTab()` in `lib/features/consumer/presentation/consumer_main_screen.dart` to switch the `IndexedStack` to the `Katalog` tab without resetting `CatalogFilterController`.
   - `ProductDetailScreen._handleAddToCart` prevents rapid double-taps, shows `Berhasil Ditambahkan!` / `Produk telah masuk ke keranjang belanja.` / `Kembali ke katalog...`, auto-dismisses, and pops cleanly back to `Katalog` preserving active district/category filters, search query, pagination, and scroll position. Failed add-to-cart keeps the customer on Detail Produk.
3. **Merchant-Specific Post-WhatsApp Cart Cleanup**
   - Added `CartStore.removeOrderedSnapshot(merchantId, orderedQuantitiesByProductId)` in `lib/features/cart/state/cart_store.dart`, strictly scoped by `merchantId` and `productId` (never by phone number), removing only ordered snapshot quantities while preserving items from other merchants (including merchants sharing the same WhatsApp number) and quantities added after checkout.
   - Updated `CartTab` (`lib/features/consumer/presentation/tabs/cart_tab.dart`) with `WidgetsBindingObserver`: records the ordered snapshot only on successful WhatsApp launch; on `AppLifecycleState.resumed`, presents the centered confirmation dialog (`Sudah mengirim pesanan?` with `Ya, sudah dikirim` and `Belum`). Choosing `Ya, sudah dikirim` removes only that merchant's ordered snapshot and displays `Pesanan Selesai!`; choosing `Belum`, dismissing, or launch failure preserves all cart items without false success feedback.
4. **Official LokalKita Android Launcher Icon & Adaptive Icon**
   - Replaced all default Flutter launcher icons (`android/app/src/main/res/mipmap-*/ic_launcher.png`) and added adaptive icon resources (`mipmap-anydpi-v26/ic_launcher.xml`, `values/ic_launcher_background.xml`, and `mipmap-*/ic_launcher_foreground.png`) rendered from the official LokalKita Rumah Gadang gonjong mark and hero green palette (`#14532D`, `#17B857`, `#E6F3EA`) with safe margins and zero new pubspec dependencies.
   - Verified `launch_background.xml` contains no default Flutter logo; Android 12+ system splash inherits `@mipmap/ic_launcher`.

---

## 3. Automated Verification & Physical-Device UAT

### Flutter Static Analysis & Automated Tests

- `flutter analyze --no-pub`: **PASS — 0 issues**.
- `flutter test --no-pub`: **PASS — 52/52 tests passed** (all 45 existing tests preserved + 7 new v1.0.1 regression tests in `test/ux_v101_refinement_test.dart`).

### Focused Physical-Device UAT (`YT4P89TOBEMNLVUW` / Model `2602DPT53G`)

- **Installation:** In-place update via `adb install -r LokalKita-v1.0.1-production-release.apk` → **Success** (`firstInstallTime=2026-12-19 06:55:08` preserved, `lastUpdateTime=2026-12-20 16:57:02`, `versionCode=2`, `versionName=1.0.1`, authenticated session preserved, no uninstall or data clear).
- **Result:** **14/14 focused UX scenarios PASS**, **0 runtime defects**:
  1. Official LokalKita adaptive launcher icon & `Version: 1.0.1` verified in Android App Info.
  2. Normal launch with preserved Online Mode session & live 45-product catalog access.
  3. Centered `Berhasil Ditambahkan!` popup, ~1.2s auto-dismiss, and automatic return to `Katalog` preserving scroll position and combined filters (`Koto Tangah` + `Minuman`).
  4. Multi-merchant cart separation for two new demonstration merchants sharing the same WhatsApp number (`Dapur Rendang Ulak Karang` Rp25.000 & `Kopi & Teh Air Pacah` Rp21.000).
  5. WhatsApp draft launch (no message sent), `Sudah mengirim pesanan?` confirmation dialog on resume, `Belum` preserving both merchants, and `Ya, sudah dikirim` displaying `Pesanan Selesai!`, removing only `Dapur Rendang Ulak Karang`, and leaving `Kopi & Teh Air Pacah` intact (`Rp21.000`, badge `1`).

---

## 4. Signed APK Metadata & Release Artifacts

| Artifact / Field | Value |
| --- | --- |
| **v1.0.1 Signed Production APK** | `D:\LokalKita-Final-Release\apk\LokalKita-v1.0.1-production-release.apk` (stored outside Git) |
| **File Size** | `53,244,582` bytes (`50.78 MB`) |
| **SHA-256 (`v1.0.1`)** | `C652A691FC56385DD637E6E45D8CD502611038B6A93E6E26CF33431A2EE3A75A` |
| **Signing Certificate Compatibility** | Identical release keystore to `v1.0.0` (`CN=LokalKita Capstone, OU=Mobile Engineering, O=LokalKita Capstone, L=Padang, ST=Sumatera Barat, C=ID`, SHA-256 `601a523681796aeccbabc30312ef9ad8a0e0bd50797637fe64ee60bddae24feb`) |
| **Preserved `v1.0.0` APK** | `D:\LokalKita-Final-Release\apk\LokalKita-v1.0.0-production-release.apk` (`B175605FCADFA635222CA8C1D0FF71309C1CEBA60B51D76EBED4B96F36F5C670`) |

---

## 5. Production Infrastructure Preservation & Known Limitations

- **Infrastructure Preservation:** Zero changes to `lokalkita-backend/**`, Railway deployment (`Root Directory: /lokalkita-backend`), PostgreSQL schema, `lokalkita_app` role permissions, or Supabase Storage RLS policies. `GET /api/v1/health` verified `200 OK`, and live PostgreSQL counts confirmed `43` active UMKM, `11` districts, `45` active products, `44` orderable products, and `45` product images.
- **Image Provenance & Demonstration Data Limitations:**
  - The 39 added product images comprise 11 AI-generated illustrative product photographs and 28 owner-supplied photographs (resized/normalized to `1024×1024` WebP; source resolution limitations of owner-supplied photos are explicitly accepted for Capstone demonstration).
  - The 39 added UMKM are fictional demonstration merchants sharing one owner-approved demonstration WhatsApp number (stored strictly in local operator configuration outside Git and never committed to source control or public documentation).
- **Historical Backend Test Limitations & Gate C3 Status:**
  - Non-mutating backend verification passed (`db:verify` 12/12 PASS; `foundation.test.js` + `deployment_readiness.test.js` 21/21 PASS).
  - Mutation-capable backend integration tests (`discovery.test.js`, `umkm.test.js`, etc.) were **not** executed against the live production database to prevent production mutations.
  - Two historical exact-count assertions (`6` products in `lokalkita-backend/tests/discovery.test.js` and `4` merchants in `lokalkita-backend/tests/umkm.test.js`) remain unmodified pending separate **Gate C3** authorization and an isolated test database.
- **Local Build Environment Workaround:**
  - Host drive `C:` had `0 GB` free during the `v1.0.1` build; Gradle build succeeded cleanly without altering project files by setting temporary `GRADLE_USER_HOME`, `TEMP`, and `TMP` to `D:\.lokalkita-build-tmp`.
