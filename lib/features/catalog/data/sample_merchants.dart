/// Informasi profil dan kontak satu UMKM yang dirujuk berdasarkan ID UMKM.
class MerchantContact {
  const MerchantContact({
    required this.id,
    required this.name,
    required this.initials,
    required this.district,
    required this.address,
    required this.story,
    required this.whatsappNumber,
    this.logoUrl,
    this.activeProductCount,
  });

  final String id;
  final String name;
  final String initials;
  final String district;
  final String address;
  final String story;

  /// Nomor WhatsApp dalam format internasional tanpa tanda '+' (mis. 62812...).
  final String whatsappNumber;
  final String? logoUrl;
  final int? activeProductCount;

  factory MerchantContact.fromApiJson(Map<String, dynamic> json) {
    String requireStr(String key) {
      final val = json[key];
      if (val is! String || val.trim().isEmpty) {
        throw FormatException('Field "$key" tidak valid pada profil UMKM.');
      }
      return val.trim();
    }

    final name = requireStr('name');
    final rawInitials = (json['initials'] as String? ?? '').trim();
    final rawLogo = json['logoUrl'];
    final rawCount = json['activeProductCount'];

    return MerchantContact(
      id: requireStr('id'),
      name: name,
      initials: rawInitials.isNotEmpty ? rawInitials : _deriveInitials(name),
      district: requireStr('district'),
      address: requireStr('address'),
      story: requireStr('story'),
      whatsappNumber: (json['whatsappNumber'] as String? ?? '').trim(),
      logoUrl: rawLogo is String && rawLogo.trim().isNotEmpty
          ? rawLogo.trim()
          : null,
      activeProductCount: rawCount is int
          ? rawCount
          : (rawCount is num ? rawCount.toInt() : null),
    );
  }

  static String _deriveInitials(String name) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    if (words.length == 1) {
      return words[0].substring(0, words[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'UM';
  }

  /// Format tampilan nomor WhatsApp yang mudah dibaca.
  String get formattedWhatsapp {
    final digits = whatsappNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return 'Kontak WhatsApp belum tersedia';
    }
    if (digits.startsWith('62') && digits.length >= 10) {
      final local = digits.substring(2);
      final p1 = local.substring(0, 3);
      final p2 = local.substring(3, 7);
      final p3 = local.substring(7);
      return '+62 $p1-$p2-$p3';
    }
    return '+$digits';
  }
}

/// Satu sumber data profil & kontak UMKM untuk Keranjang dan Profil UMKM.
///
/// Catatan privasi & pengujian:
/// - Nomor di bawah ini adalah nomor placeholder dummy (bukan kontak nyata)
///   dan tidak boleh dikirimi pesan WhatsApp sungguhan.
/// - Pengujian pembukaan WhatsApp pada perangkat fisik hanya boleh memakai
///   kontak uji yang telah memberikan izin eksplisit, dan cukup memeriksa
///   draf pesan tanpa menekan Kirim.
abstract final class SampleMerchants {
  static const List<MerchantContact> items = <MerchantContact>[
    MerchantContact(
      id: 'umkm-dapur-uni-rani',
      name: 'Dapur Uni Rani',
      initials: 'UR',
      district: 'Pauh',
      address: 'Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang',
      story:
          'Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis, Dapur Uni Rani memanggang brownies cokelat dan bolu pisang raja segar setiap pagi menggunakan bahan pilihan tanpa pengawet untuk mahasiswa dan keluarga sekitar Unand.',
      whatsappNumber: '6281200000001',
    ),
    MerchantContact(
      id: 'umkm-kopi-ranah-minang',
      name: 'Kopi Ranah Minang',
      initials: 'KR',
      district: 'Padang Barat',
      address: 'Jl. Khatib Sulaiman No. 42, Kec. Padang Barat, Kota Padang',
      story:
          'Kopi Ranah Minang meracik biji kopi arabika dan robusta petani lokal Sumatera Barat bersama gula aren organik menjadi kopi susu botolan siap dinikmati setiap hari.',
      whatsappNumber: '6281200000002',
    ),
    MerchantContact(
      id: 'umkm-sanjai-kriya-uni-eli',
      name: 'Sanjai & Kriya Uni Eli',
      initials: 'UE',
      district: 'Padang Utara',
      address: 'Jl. Prof. Dr. Hamka No. 27, Kec. Padang Utara, Kota Padang',
      story:
          'Usaha keluarga khas Minang yang menghadirkan keripik sanjai balado renyah dan aneka oleh-oleh lokal Kota Padang dengan bumbu cabai merah racikan turun-temurun.',
      whatsappNumber: '6281200000003',
    ),
  ];

  static MerchantContact? findById(String merchantId) {
    for (final merchant in items) {
      if (merchant.id == merchantId) {
        return merchant;
      }
    }
    return null;
  }

  static String? whatsappNumberOf(String merchantId) {
    return findById(merchantId)?.whatsappNumber;
  }
}
