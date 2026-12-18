import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../catalog/data/sample_merchants.dart';
import '../state/cart_store.dart';

typedef ExternalUriLauncher = Future<bool> Function(Uri uri);
typedef MerchantPhoneResolver = String? Function(String merchantId);

/// Status hasil pembukaan draf pesanan ke WhatsApp.
enum WhatsAppLaunchStatus {
  launched,
  missingPhoneNumber,
  launchFailed,
}

/// Hasil pemanggilan pembukaan WhatsApp Click to Chat.
class WhatsAppOrderLaunchResult {
  const WhatsAppOrderLaunchResult({
    required this.status,
    this.uri,
    this.draftMessage,
    this.errorMessage,
  });

  final WhatsAppLaunchStatus status;
  final Uri? uri;
  final String? draftMessage;
  final String? errorMessage;

  bool get isSuccess => status == WhatsAppLaunchStatus.launched;
}

/// Pembentuk draf pesan dan pembuka WhatsApp Click to Chat (`wa.me`).
abstract final class WhatsAppOrderLauncher {
  static ExternalUriLauncher _launcher = _defaultLauncher;
  static MerchantPhoneResolver _phoneResolver =
      SampleMerchants.whatsappNumberOf;

  static Future<bool> _defaultLauncher(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @visibleForTesting
  static void setTestOverrides({
    ExternalUriLauncher? launcher,
    MerchantPhoneResolver? phoneResolver,
  }) {
    if (launcher != null) {
      _launcher = launcher;
    }
    if (phoneResolver != null) {
      _phoneResolver = phoneResolver;
    }
  }

  @visibleForTesting
  static void resetTestOverrides() {
    _launcher = _defaultLauncher;
    _phoneResolver = SampleMerchants.whatsappNumberOf;
  }

  /// Menormalkan nomor telepon ke digit internasional (mis. 0812... -> 62812...).
  static String normalizePhoneNumber(String? rawNumber) {
    if (rawNumber == null) {
      return '';
    }
    final digitsOnly = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return '';
    }
    final normalized = digitsOnly.startsWith('0')
        ? '62${digitsOnly.substring(1)}'
        : digitsOnly;
    if (normalized.length < 8) {
      return '';
    }
    return normalized;
  }

  /// Menyusun draf teks pesanan untuk satu kelompok UMKM pada saat tombol ditekan.
  static String buildOrderDraft(MerchantCartGroup group) {
    final buffer = StringBuffer()
      ..writeln(
        'Halo ${group.merchantName}, saya ingin memesan produk berikut dari LokalKita:',
      );

    for (final item in group.items) {
      buffer.writeln(
        '- ${item.product.name} x${item.quantity} (${item.formattedSubtotal})',
      );
    }

    buffer
      ..writeln('Perkiraan subtotal: ${group.formattedSubtotal}')
      ..write('Mohon informasi ketersediaan dan konfirmasi pesanan. Terima kasih.');

    return buffer.toString();
  }

  /// Membangun URI Click to Chat `https://wa.me/<nomor>?text=<draf-encoded>`.
  static Uri? buildWhatsAppUri({
    required String? rawPhoneNumber,
    required MerchantCartGroup group,
  }) {
    final draft = buildOrderDraft(group);
    return buildChatUri(rawPhoneNumber: rawPhoneNumber, message: draft);
  }

  /// Menyusun pesan sapaan umum untuk tombol Chat WhatsApp di Profil UMKM.
  static String buildGeneralChatMessage(String merchantName) {
    return 'Halo $merchantName, saya ingin bertanya tentang produk UMKM Anda di LokalKita.';
  }

  /// Membangun URI Click to Chat `https://wa.me/<nomor>?text=<pesan-encoded>`.
  static Uri? buildChatUri({
    required String? rawPhoneNumber,
    required String message,
  }) {
    final phone = normalizePhoneNumber(rawPhoneNumber);
    if (phone.isEmpty) {
      return null;
    }
    final encodedText = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/$phone?text=$encodedText');
  }

  /// Membuka WhatsApp dengan draf pesanan kelompok UMKM yang dipilih.
  static Future<WhatsAppOrderLaunchResult> openOrderDraft(
    MerchantCartGroup group,
  ) {
    final draft = buildOrderDraft(group);
    return _launchWithMessage(
      merchantId: group.merchantId,
      merchantName: group.merchantName,
      message: draft,
    );
  }

  /// Membuka percakapan WhatsApp umum dengan UMKM dari halaman Profil UMKM.
  static Future<WhatsAppOrderLaunchResult> openGeneralChat({
    required String merchantId,
    required String merchantName,
  }) {
    final message = buildGeneralChatMessage(merchantName);
    return _launchWithMessage(
      merchantId: merchantId,
      merchantName: merchantName,
      message: message,
    );
  }

  static Future<WhatsAppOrderLaunchResult> _launchWithMessage({
    required String merchantId,
    required String merchantName,
    required String message,
  }) async {
    final rawPhone = _phoneResolver(merchantId);
    final uri = buildChatUri(rawPhoneNumber: rawPhone, message: message);

    if (uri == null) {
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.missingPhoneNumber,
        draftMessage: message,
        errorMessage: 'Nomor WhatsApp $merchantName belum tersedia.',
      );
    }

    try {
      final launched = await _launcher(uri);
      if (!launched) {
        return WhatsAppOrderLaunchResult(
          status: WhatsAppLaunchStatus.launchFailed,
          uri: uri,
          draftMessage: message,
          errorMessage:
              'Gagal membuka WhatsApp. Pastikan WhatsApp atau browser tersedia di perangkat.',
        );
      }
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.launched,
        uri: uri,
        draftMessage: message,
      );
    } catch (_) {
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.launchFailed,
        uri: uri,
        draftMessage: message,
        errorMessage:
            'Gagal membuka WhatsApp. Pastikan WhatsApp atau browser tersedia di perangkat.',
      );
    }
  }
}
