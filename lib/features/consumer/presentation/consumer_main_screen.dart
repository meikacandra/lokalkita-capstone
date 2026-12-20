import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/app_services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/consumer_app_header.dart';
import '../../auth/state/demo_session.dart';
import '../../cart/state/cart_store.dart';
import '../../catalog/state/catalog_filter_controller.dart';
import 'tabs/cart_tab.dart';
import 'tabs/catalog_tab.dart';
import 'tabs/home_tab.dart';

/// Halaman utama konsumen dengan navigasi bawah 3 tab: Beranda, Katalog, Keranjang.
class ConsumerMainScreen extends StatefulWidget {
  const ConsumerMainScreen({
    super.key,
    this.showDemoNotice = true,
  });

  final bool showDemoNotice;

  /// Sinyal ringan agar layar detail produk dapat mengembalikan pengguna ke tab
  /// Katalog sambil mempertahankan filter, pencarian, dan pagination aktif.
  static final ValueNotifier<int> _catalogReturnSignal = ValueNotifier<int>(0);

  /// Meminta shell konsumen berpindah ke tab Katalog tanpa mereset filter aktif.
  static void requestCatalogTab() {
    _catalogReturnSignal.value++;
  }

  @override
  State<ConsumerMainScreen> createState() => _ConsumerMainScreenState();
}

class _ConsumerMainScreenState extends State<ConsumerMainScreen> {
  static const int _homeTabIndex = 0;
  static const int _catalogTabIndex = 1;

  int _currentIndex = _homeTabIndex;
  bool _hasShownDemoNotice = false;
  final CatalogFilterController _catalogFilterController =
      CatalogFilterController();

  @override
  void dispose() {
    ConsumerMainScreen._catalogReturnSignal
        .removeListener(_handleCatalogReturnSignal);
    _catalogFilterController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    ConsumerMainScreen._catalogReturnSignal
        .addListener(_handleCatalogReturnSignal);
    if (widget.showDemoNotice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _hasShownDemoNotice) {
          return;
        }
        _hasShownDemoNotice = true;
        final messenger = ScaffoldMessenger.of(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Mode demo · Menggunakan data contoh',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              backgroundColor: AppColors.primaryButton,
            ),
          );
      });
    }
  }

  void _handleCatalogReturnSignal() {
    if (!mounted) {
      return;
    }
    _selectTab(_catalogTabIndex);
  }

  void _selectTab(int index) {
    if (_currentIndex == index) {
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _currentIndex = index;
    });
  }

  void _openCatalogWithSearch(String query) {
    _catalogFilterController.applyPreset(query: query);
    _selectTab(_catalogTabIndex);
  }

  void _openCatalogWithCategory(String category, {String? categoryId}) {
    _catalogFilterController.applyPreset(
      category: category,
      categoryId: categoryId,
    );
    _selectTab(_catalogTabIndex);
  }

  void _openCatalogWithDistrict(String district) {
    _catalogFilterController.applyPreset(district: district);
    _selectTab(_catalogTabIndex);
  }

  void _openCatalogAll() {
    _catalogFilterController.reset();
    _selectTab(_catalogTabIndex);
  }

  Future<void> _handleLogout() async {
    await AppServices.instance.sessionController?.logout();
    DemoSession.clear();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ConsumerAppHeader(onLogout: _handleLogout),
              Expanded(
                child: IndexedStack(
                  index: _currentIndex,
                  children: [
                    HomeTab(
                      onOpenCatalog: _openCatalogAll,
                      onSearchSubmitted: _openCatalogWithSearch,
                      onCategorySelected: (category, {String? categoryId}) =>
                          _openCatalogWithCategory(
                        category,
                        categoryId: categoryId,
                      ),
                      onDistrictSelected: _openCatalogWithDistrict,
                    ),
                    CatalogTab(
                      filterController: _catalogFilterController,
                    ),
                    CartTab(
                      onAddProducts: _openCatalogAll,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.cardBackground,
            border: Border(
              top: BorderSide(color: AppColors.cardBorder, width: 1),
            ),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: AppColors.cardBackground,
              surfaceTintColor: Colors.transparent,
              indicatorColor: AppColors.bannerBackground,
              indicatorShape: const StadiumBorder(),
              height: 68,
              labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
                (states) {
                  final isSelected = states.contains(WidgetState.selected);
                  return TextStyle(
                    color: isSelected
                        ? AppColors.brandGreen
                        : AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  );
                },
              ),
              iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
                (states) {
                  final isSelected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    color: isSelected
                        ? AppColors.brandGreen
                        : AppColors.textSecondary,
                    size: 22,
                  );
                },
              ),
            ),
            child: ListenableBuilder(
              listenable: CartStore.instance,
              builder: (context, _) {
                final totalCartUnits = CartStore.instance.totalQuantity;
                final cartIcon = _CartNavIcon(totalUnits: totalCartUnits);

                return NavigationBar(
                  key: const Key('consumer_bottom_nav'),
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    const NavigationDestination(
                      key: Key('nav_tab_home'),
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_outlined),
                      label: 'Beranda',
                    ),
                    const NavigationDestination(
                      key: Key('nav_tab_catalog'),
                      icon: Icon(Icons.grid_view_outlined),
                      selectedIcon: Icon(Icons.grid_view_outlined),
                      label: 'Katalog',
                    ),
                    NavigationDestination(
                      key: const Key('nav_tab_cart'),
                      icon: cartIcon,
                      selectedIcon: cartIcon,
                      label: 'Keranjang',
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CartNavIcon extends StatelessWidget {
  const _CartNavIcon({required this.totalUnits});

  final int totalUnits;

  @override
  Widget build(BuildContext context) {
    if (totalUnits <= 0) {
      return const Icon(Icons.shopping_cart_outlined);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.shopping_cart_outlined),
        const SizedBox(width: 4),
        Container(
          key: const Key('cart_nav_badge'),
          height: 18,
          constraints: const BoxConstraints(minWidth: 18),
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: const BoxDecoration(
            color: AppColors.brandGreen,
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
          alignment: Alignment.center,
          child: Text(
            '$totalUnits',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
        ),
      ],
    );
  }
}
