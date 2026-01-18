import 'dart:typed_data';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// Lớp này dùng để tạo hóa đơn PDF từ giao dịch
// Cho phép chia sẻ file PDF qua các ứng dụng khác
class PdfInvoiceService {
  // Tạo và chia sẻ hóa đơn PDF cho một giao dịch
  static Future<void> createAndShareInvoice(InventoryTransaction trans) async {
    // Tạo document PDF mới
    final pdf = pw.Document();

    // Tải font Roboto hỗ trợ tiếng Việt
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    final formatCurrency = NumberFormat('#,###');
    final formatDate = DateFormat('HH:mm - dd/MM/yyyy');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("EzBiz - QUẢN LÝ KHO",
                        style: pw.TextStyle(
                            font: boldFont,
                            fontSize: 18,
                            color: PdfColors.indigo)),
                    pw.Text("HOÁ ĐƠN GIAO DỊCH",
                        style: pw.TextStyle(font: boldFont, fontSize: 20)),
                  ],
                ),
                pw.Divider(thickness: 2),
                pw.SizedBox(height: 20),

                // Thông tin chung
                pw.Text("Mã giao dịch: ${trans.id.toUpperCase()}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Ngày lập: ${formatDate.format(trans.timestamp)}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.SizedBox(height: 30),

                // Bảng chi tiết
                pw.TableHelper.fromTextArray(
                  context: context,
                  border: pw.TableBorder.all(),
                  headerStyle:
                      pw.TextStyle(font: boldFont, color: PdfColors.white),
                  headerDecoration:
                      const pw.BoxDecoration(color: PdfColors.indigo),
                  cellStyle: pw.TextStyle(font: font),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                  },
                  headers: ['Tên sản phẩm', 'SL', 'Đơn giá', 'Thành tiền'],
                  data: [
                    [
                      trans.productName,
                      '${trans.quantity}',
                      '${formatCurrency.format(trans.priceAtTime)}',
                      '${formatCurrency.format(trans.totalValue)}',
                    ],
                  ],
                ),

                pw.SizedBox(height: 20),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text("TỔNG CỘNG: ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16)),
                    pw.Text("${formatCurrency.format(trans.totalValue)} vnđ",
                        style: pw.TextStyle(
                            font: boldFont,
                            fontSize: 16,
                            color: PdfColors.red)),
                  ],
                ),

                pw.SizedBox(height: 40),
                pw.Text("Ghi chú: ${trans.note.isEmpty ? "..." : trans.note}",
                    style: pw.TextStyle(
                        font: font, fontStyle: pw.FontStyle.italic)),

                pw.Spacer(),
                pw.Center(
                  child: pw.Text("Cảm ơn quý khách đã tin dùng EzBiz!",
                      style: pw.TextStyle(font: font, color: PdfColors.grey)),
                ),
              ],
            ),
          );
        },
      ),
    );

    // Hiển thị hộp thoại chia sẻ file PDF
    await Printing.sharePdf(
        bytes: await pdf.save(), filename: 'invoice_${trans.id}.pdf');
  }
}
