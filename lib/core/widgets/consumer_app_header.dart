import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'lokal_kita_banner.dart';

/// Header utama konsumen dengan logo LokalKita dan tombol Keluar.
class ConsumerAppHeader extends StatelessWidget {
  const ConsumerAppHeader({
    super.key,
    required this.onLogout,
  });

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: LokalKitaWordmark(fontSize: 22),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppColors.errorSurface,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: const Key('consumer_logout_button'),
              onTap: onLogout,
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 16,
                      color: AppColors.error,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Keluar',
                      style: TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
