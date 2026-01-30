import 'package:intl/intl.dart';

// Class định dạng tiền VN
class CurrencyFormat {
  static String format(double amount) {
    // Sử dụng locale 'vi_VN' để có dấu chấm phân cách hàng nghìn (.)
    final formatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'vnđ');
    return formatter.format(amount);
  }
}
