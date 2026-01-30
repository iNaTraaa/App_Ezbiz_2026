import 'package:flutter/services.dart';
import 'package:intl/intl.dart'; // Bạn nhớ thêm package intl vào pubspec.yaml nếu muốn dùng chuẩn, hoặc dùng logic regex bên dưới

class Formatter extends TextInputFormatter {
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


    // Sử dụng Regex để thêm dấu chấm
    String newString = NumberFormat("#,###", "vi_VN").format(int.parse(valueToFormat)).replaceAll(",", ".");
    
    // Trả về giá trị mới và giữ con trỏ ở cuối dòng
    return TextEditingValue(
      text: newString,
      selection: TextSelection.collapsed(offset: newString.length),
    );
  }
}