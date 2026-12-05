// noinspection SpellCheckingInspection
class PhoneNumberUtils {
  PhoneNumberUtils._();

  /// E.164 ফরম্যাট ভ্যালিডেশনের রেগুলার এক্সপ্রেশন:
  /// '+' দিয়ে শুরু হবে, প্রথম ডিজিট ১-৯ এবং মোট ৭ থেকে ১৫টি ডিজিট থাকবে।
  static final RegExp _e164RegExp = RegExp(r'^\+[1-9]\d{6,14}$');
  static final RegExp _bdTrunkZeroRegExp = RegExp(r'^\+8800(1[3-9]\d{8})$');
  static final RegExp _nonDigitRegExp = RegExp(r'[^\d]');

  static const Map<String, String> _banglaToAsciiDigits = {
    '০': '0',
    '১': '1',
    '২': '2',
    '৩': '3',
    '৪': '4',
    '৫': '5',
    '৬': '6',
    '৭': '7',
    '৮': '8',
    '৯': '9',
  };

  /// বাংলা ডিজিট (০-৯) থাকলে ইংরেজি ডিজিটে (0-9) রূপান্তর করে।
  static String _toAsciiDigits(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_banglaToAsciiDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// যেকোনো স্পেস, ড্যাশ, ব্র্যাকেট বা ডট মুছে ফেলে ক্লিন স্ট্রিং তৈরি করে।
  static String clean(String phone) {
    var value = _toAsciiDigits(phone.trim());
    if (value.isEmpty) {
      return '';
    }

    var hasPlus = value.startsWith('+');
    if (!hasPlus && value.startsWith('00')) {
      hasPlus = true;
      value = value.substring(2);
    }

    // প্লাস ও সব ডিজিট ছাড়া বাকি সব চিহ্ন (স্পেস, ড্যাশ, ব্র্যাকেট) মুছে ফেলা
    final digits = value.replaceAll(_nonDigitRegExp, '');
    if (digits.isEmpty) {
      return '';
    }

    var result = hasPlus ? '+$digits' : digits;

    // বাংলাদেশি নম্বরে ভুলবশত +88001... এলে +8801... এ ঠিক করে নেওয়া
    final bdMatch = _bdTrunkZeroRegExp.firstMatch(result);
    if (bdMatch != null) {
      result = '+880${bdMatch.group(1)}';
    }

    return result;
  }

  /// ফোন নম্বরকে আন্তর্জাতিক E.164 ফরম্যাটে রূপান্তর করে।
  static String normalize(String phone) {
    final cleaned = clean(phone);

    if (cleaned.isEmpty) {
      throw const FormatException('Phone number cannot be empty.');
    }

    if (!cleaned.startsWith('+')) {
      throw const FormatException(
        'Phone number must include an international country code starting with "+".',
      );
    }

    return cleaned;
  }

  /// আন্তর্জাতিক E.164 ফরম্যাট যাচাইকরণ।
  static bool isValid(String phone) {
    final cleaned = clean(phone);
    return _e164RegExp.hasMatch(cleaned);
  }

  /// একবারে নম্বর ক্লিন, নরমালাইজ এবং ভ্যালিডেট করে।
  static String normalizeAndValidate(String phone) {
    final normalized = normalize(phone);

    if (!_e164RegExp.hasMatch(normalized)) {
      throw const FormatException(
        'Phone number is not a valid ITU-T E.164 number.',
      );
    }

    return normalized;
  }

  /// কোনো এক্সেপশন ছাড়াই ভ্যালিড E.164 নম্বর অথবা null রিটার্ন করে।
  static String? tryNormalize(String? phone) {
    if (phone == null) return null;
    final cleaned = clean(phone);
    return _e164RegExp.hasMatch(cleaned) ? cleaned : null;
  }
}
