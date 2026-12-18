import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../catalog/data/sample_merchants.dart';
import '../../catalog/models/product.dart';
import '../models/cart_validation_models.dart';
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
  static final RegExp _canonicalIndonesiaPhoneRegex = RegExp(r'^62[0-9]{8,13}$');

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

  /// Memvalidasi nomor WhatsApp kanonik Indonesia E.164 (`^62[0-9]{8,13}$`).
  static bool isValidCanonicalIndonesiaNumber(String? number) {
    if (number == null) {
      return false;
    }
    return _canonicalIndonesiaPhoneRegex.hasMatch(number.trim());
  }

  /// Menyusun draf teks pesanan Demo Mode untuk satu kelompok UMKM.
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

  /// Menyusun draf pesan pesanan kanonik (Online Mode) eksklusif dari respons
  /// `200 OK` `POST /api/v1/cart/validate`.
  static String buildVerifiedOrderDraft(ValidatedCartResponse validated) {
    final buffer = StringBuffer()
      ..writeln(
        'Halo Kak, saya menemukan produk ${validated.merchant.name} melalui LokalKita dan ingin memesan:',
      )
      ..writeln();

    for (var i = 0; i < validated.items.length; i++) {
      final item = validated.items[i];
      final unitPriceFormatted = Product.formatRupiah(item.unitPrice);
      final lineSubtotalFormatted = Product.formatRupiah(item.lineSubtotal);
      buffer
        ..writeln('${i + 1}. ${item.name}')
        ..writeln(
          '   ${item.quantity} ${item.unit} × $unitPriceFormatted = $lineSubtotalFormatted',
        );
    }

    final merchantSubtotalFormatted =
        Product.formatRupiah(validated.merchantSubtotal);
    buffer
      ..writeln()
      ..writeln('Perkiraan subtotal: $merchantSubtotalFormatted')
      ..writeln()
      ..writeln(
        'Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.',
      )
      ..writeln()
      ..write('Terima kasih.');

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

  /// Membangun URI Click to Chat untuk pesanan Online Mode yang sudah tervalidasi server.
  static Uri? buildVerifiedWhatsAppUri(ValidatedCartResponse validated) {
    final phone = validated.merchant.whatsappNumber.trim();
    if (!isValidCanonicalIndonesiaNumber(phone)) {
      return null;
    }
    final draft = buildVerifiedOrderDraft(validated);
    final encodedText = Uri.encodeComponent(draft);
    return Uri.parse('https://wa.me/$phone?text=$encodedText');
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

  /// Membuka WhatsApp dengan draf pesanan Demo Mode untuk kelompok UMKM yang dipilih.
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

  /// Membuka WhatsApp dengan draf pesanan tervalidasi server (Online Mode).
  ///
  /// Memastikan nomor tujuan memenuhi format kanonik `^62[0-9]{8,13}$` dan
  /// tidak melakukan double URL encoding. Konsumen menekan Kirim secara manual.
  static Future<WhatsAppOrderLaunchResult> openVerifiedOrderDraft(
    ValidatedCartResponse validated,
  ) async {
    final draft = buildVerifiedOrderDraft(validated);
    final uri = buildVerifiedWhatsAppUri(validated);
    if (uri == null) {
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.missingPhoneNumber,
        draftMessage: draft,
        errorMessage:
            'Nomor WhatsApp ${validated.merchant.name} tidak valid atau belum tersedia.',
      );
    }

    try {
      final launched = await _launcher(uri);
      if (!launched) {
        return WhatsAppOrderLaunchResult(
          status: WhatsAppLaunchStatus.launchFailed,
          uri: uri,
          draftMessage: draft,
          errorMessage:
              'Gagal membuka WhatsApp. Pastikan WhatsApp atau browser tersedia di perangkat.',
        );
      }
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.launched,
        uri: uri,
        draftMessage: draft,
      );
    } catch (_) {
      return WhatsAppOrderLaunchResult(
        status: WhatsAppLaunchStatus.launchFailed,
        uri: uri,
        draftMessage: draft,
        errorMessage:
            'Gagal membuka WhatsApp. Pastikan WhatsApp atau browser tersedia di perangkat.',
      );
    }
  }

  /// Membuka percakapan WhatsApp umum dengan UMKM dari halaman Profil UMKM.
  static Future<WhatsAppOrderLaunchResult> openGeneralChat({
    required String merchantId,
    required String merchantName,
    String? directPhoneNumber,
  }) {
    final message = buildGeneralChatMessage(merchantName);
    return _launchWithMessage(
      merchantId: merchantId,
      merchantName: merchantName,
      message: message,
      directPhoneNumber: directPhoneNumber,
    );
  }

  static Future<WhatsAppOrderLaunchResult> _launchWithMessage({
    required String merchantId,
    required String merchantName,
    required String message,
    String? directPhoneNumber,
  }) async {
    final rawPhone = directPhoneNumber ?? _phoneResolver(merchantId);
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
