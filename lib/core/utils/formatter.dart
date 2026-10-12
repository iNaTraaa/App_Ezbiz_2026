import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class Formatter extends TextInputFormatter {
  // Hàm tĩnh hỗ trợ format số có dấu chấm phân cách hàng nghìn (VD: 100000 -> 100.000)
  static String format(num amount) {
    return NumberFormat("#,###", "vi_VN").format(amount).replaceAll(",", ".");
  }

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    
    // Nếu rỗng thì trả về rỗng
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Loại bỏ các ký tự không phải số (bao gồm cả dấu chấm cũ)
    String valueToFormat = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Xử lý trường hợp xóa hết số nhưng vẫn còn ký tự lạ
    if (valueToFormat.isEmpty) {
      return newValue.copyWith(text: '');
    }

    num parsedValue = num.tryParse(valueToFormat) ?? 0;
    String newString = NumberFormat("#,###", "vi_VN").format(parsedValue).replaceAll(",", ".");
    
    // Trả về giá trị mới và giữ con trỏ ở cuối dòng
    return TextEditingValue(
      text: newString,
      selection: TextSelection.collapsed(offset: newString.length),
    );
  }
}