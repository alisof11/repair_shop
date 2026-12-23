import 'package:url_launcher/url_launcher.dart';

class WhatsAppHelper {
  /// تنظيف رقم الهاتف وإزالة المسافات والرموز الزائدة
  static String cleanPhoneNumber(String rawPhone, {String defaultCountryCode = '963'}) {
    // إبقاء الأرقام فقط
    var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';

    // إزالة البادئة الدولية 00 إن وجدت
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    }

    // إذا كان الرقم يبدأ بـ 0 (مثل 09xxxxxxxx) نستبدل الصفر برمز الدولة الافتراضي
    if (digits.startsWith('0') && defaultCountryCode.isNotEmpty) {
      digits = '$defaultCountryCode${digits.substring(1)}';
    }

    return digits;
  }

  /// إرسال إشعار واتساب بأن الجهاز أصبح «جاهز للتسليم»
  static Future<bool> sendReadyNotification({
    required String phone,
    required String customerName,
    required String deviceModel,
    required double finalPrice,
    String issue = '',
    String shopName = 'عالم الصيانة',
    String note = '',
    String defaultCountryCode = '963',
  }) async {
    final cleanedPhone = cleanPhoneNumber(
      phone,
      defaultCountryCode: defaultCountryCode,
    );
    if (cleanedPhone.isEmpty) return false;

    final buffer = StringBuffer();
    buffer.writeln('مرحباً ${customerName.trim().isEmpty ? 'زبوننا الكريم' : customerName.trim()}،');
    buffer.writeln('نود إعلامك بأن جهازك ($deviceModel) أصبح جاهزاً للتسليم في ورشة $shopName.');

    if (issue.trim().isNotEmpty) {
      buffer.writeln('العطل: ${issue.trim()}');
    }

    buffer.writeln('المبلغ المطلوب: \$${finalPrice.toStringAsFixed(2)}');

    if (note.trim().isNotEmpty) {
      buffer.writeln('ملاحظة: ${note.trim()}');
    }

    buffer.write('نرحب بزيارتك لاستلام الجهاز.');

    final encodedMessage = Uri.encodeComponent(buffer.toString());
    final uri = Uri.parse('https://wa.me/$cleanedPhone?text=$encodedMessage');

    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}