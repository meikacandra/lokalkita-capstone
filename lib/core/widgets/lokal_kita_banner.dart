import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Banner aplikasi LokalKita dengan motif lingkaran halus, logo bergaya atap
/// Rumah Gadang khas Minangkabau, dan tagline "Discover Nearby, Support Local".
class LokalKitaBanner extends StatelessWidget {
  const LokalKitaBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.bannerBackground,
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: CustomPaint(
          painter: _BannerRingsPainter(),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LokalKitaWordmark(),
                SizedBox(height: 6),
                Text(
                  'Discover Nearby, Support Local',
                  style: TextStyle(
                    color: AppColors.brandGreen,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wordmark vektor LokalKita dengan huruf "i" bergaya atap Rumah Gadang.
class LokalKitaWordmark extends StatelessWidget {
  const LokalKitaWordmark({
    super.key,
    this.fontSize = 27,
  });

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scale = fontSize / 27;
    final baseStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1.0,
      letterSpacing: -0.6 * scale,
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'Lokal ',
            style: baseStyle.copyWith(color: AppColors.textPrimary),
          ),
          Text(
            'K',
            style: baseStyle.copyWith(color: AppColors.brandGreen),
          ),
          SizedBox(
            width: 20 * scale,
            height: 33 * scale,
            child: const CustomPaint(
              painter: _RumahGadangIPainter(),
            ),
          ),
          Text(
            'ta',
            style: baseStyle.copyWith(color: AppColors.brandGreen),
          ),
        ],
      ),
    );
  }
}

/// Menggambar huruf "i" bergaya pilar hijau dengan mahkota atap gonjong
/// Rumah Gadang di atasnya.
class _RumahGadangIPainter extends CustomPainter {
  const _RumahGadangIPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 20;
    final sy = size.height / 33;
    final centerX = size.width / 2;

    // 1. Batang huruf "i" (pilar hijau terang dengan garis tepi gelap)
    final stemRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, size.height - 9.2 * sy),
        width: 5.8 * sx,
        height: 15.2 * sy,
      ),
      Radius.circular(2.2 * sx),
    );

    final fillPaint = Paint()
      ..color = AppColors.brandGreenBright
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * sx
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    canvas.drawRRect(stemRect, fillPaint);
    canvas.drawRRect(stemRect, strokePaint);

    // 2. Siluet atap gonjong Rumah Gadang di atas huruf "i"
    final roofPath = Path()
      ..moveTo(1.2 * sx, 2.0 * sy)
      ..quadraticBezierTo(5.6 * sx, 10.6 * sy, centerX - 1.6 * sx, 10.0 * sy)
      ..lineTo(centerX, 7.0 * sy)
      ..lineTo(centerX + 1.6 * sx, 10.0 * sy)
      ..quadraticBezierTo(
        size.width - 5.6 * sx,
        10.6 * sy,
        size.width - 1.2 * sx,
        2.0 * sy,
      )
      ..quadraticBezierTo(
        size.width - 2.6 * sx,
        12.0 * sy,
        size.width - 5.2 * sx,
        13.8 * sy,
      )
      ..quadraticBezierTo(centerX, 12.2 * sy, 5.2 * sx, 13.8 * sy)
      ..quadraticBezierTo(2.6 * sx, 12.0 * sy, 1.2 * sx, 2.0 * sy)
      ..close();

    canvas.drawPath(roofPath, fillPaint);
    canvas.drawPath(roofPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Menggambar motif lengkung lingkaran konsentris halus di sisi kanan banner.
class _BannerRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ringPaint = Paint()
      ..color = AppColors.bannerAccentRing
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final center = Offset(size.width * 0.90, size.height * 0.12);
    const radii = <double>[44, 68, 92, 116, 140];
    for (final radius in radii) {
      canvas.drawCircle(center, radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
