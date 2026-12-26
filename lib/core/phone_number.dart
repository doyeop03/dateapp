import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// 국내 010과 국제 번호를 동일한 E.164 키로 비교합니다.
String? normalizePhone(String value) {
  final input = value.replaceAll(RegExp(r'[\s().-]'), '');
  if (RegExp(r'^010\d{8}$').hasMatch(input)) return '+82${input.substring(1)}';
  if (!RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(input)) return null;
  if (input.startsWith('+82')) {
    return RegExp(r'^\+8210\d{8}$').hasMatch(input) ? input : null;
  }
  try {
    final number = PhoneNumber.parse(input);
    return number.isValid() ? number.international : null;
  } on Exception {
    return null;
  }
}

String maskedPhone(String number) {
  final value = number.startsWith('+8210')
      ? '010${number.substring(5)}'
      : number;
  return '${value.substring(0, value.length - 8 < 3 ? 3 : value.length - 8)}-****-${value.substring(value.length - 4)}';
}
