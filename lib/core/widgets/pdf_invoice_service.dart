import 'dart:typed_data';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/fnb/history/models/fnb_order_model.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfInvoiceService {
  static Future<void> createAndShareInvoice(List<InventoryTransaction> invoiceGroup) async {
    if (invoiceGroup.isEmpty) return;

    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    final formatCurrency = NumberFormat('#,###');
    final formatDate = DateFormat('HH:mm - dd/MM/yyyy');

    // Lấy thông tin chung từ item đầu tiên
    InventoryTransaction firstItem = invoiceGroup.first;
    bool isImport = firstItem.type == 'import';
    
    // Tính tổng tiền của hóa đơn
    double totalInvoiceValue = invoiceGroup.fold(0, (sum, item) => sum + item.totalValue);

    // Chuẩn bị dữ liệu bảng (Danh sách các món hàng)
    final tableData = invoiceGroup.map((item) {
      return [
        item.productName,
        '${item.quantity}',
        formatCurrency.format(item.priceAtTime),
        formatCurrency.format(item.totalValue),
      ];
    }).toList();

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
                    pw.Text(isImport ? "PHIẾU NHẬP KHO" : "PHIẾU XUẤT KHO",
                        style: pw.TextStyle(font: boldFont, fontSize: 20)),
                  ],
                ),
                pw.Divider(thickness: 2),
                pw.SizedBox(height: 20),

                // Thông tin chung
                pw.Text("Mã giao dịch (Ref): ${firstItem.id.substring(0, 8).toUpperCase()}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Ngày lập: ${formatDate.format(firstItem.timestamp)}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.SizedBox(height: 30),

                // Bảng chi tiết
                pw.TableHelper.fromTextArray(
                  context: context,
                  border: pw.TableBorder.all(),
                  headerStyle: pw.TextStyle(font: boldFont, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
                  cellStyle: pw.TextStyle(font: font),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                  },
                  headers: ['Tên sản phẩm', 'SL', 'Đơn giá', 'Thành tiền'],
                  data: tableData, // Đưa danh sách vào bảng
                ),

                pw.SizedBox(height: 20),
                
                // Tổng tiền
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text("TỔNG CỘNG: ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16)),
                    pw.Text("${formatCurrency.format(totalInvoiceValue)} vnđ",
                        style: pw.TextStyle(
                            font: boldFont,
                            fontSize: 16,
                            color: PdfColors.red)),
                  ],
                ),

                pw.SizedBox(height: 40),
                if (firstItem.note.isNotEmpty)
                  pw.Text("Ghi chú: ${firstItem.note}",
                      style: pw.TextStyle(font: font, fontStyle: pw.FontStyle.italic)),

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

    await Printing.sharePdf(
        bytes: await pdf.save(), filename: 'invoice_${firstItem.id.substring(0, 6)}.pdf');
  }

  // Hàm in hóa đơn Bán lẻ 
  static Future<void> createAndShareOrder(OrderModel order) async {
    final pdf = pw.Document();

    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();
    final formatCurrency = NumberFormat('#,###', 'vi_VN');
    final formatDate = DateFormat('HH:mm - dd/MM/yyyy');

    final tableData = order.items.map((item) {
      return [
        item.productName,
        '${item.quantity}',
        formatCurrency.format(item.price),
        formatCurrency.format(item.price * item.quantity),
      ];
    }).toList();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("EzBiz - CỬA HÀNG", 
                        style: pw.TextStyle(font: boldFont, fontSize: 18, color: PdfColors.indigo)),
                    pw.Text("HOÁ ĐƠN BÁN LẺ",
                        style: pw.TextStyle(font: boldFont, fontSize: 20)),
                  ],
                ),
                pw.Divider(thickness: 2),
                pw.SizedBox(height: 20),

                pw.Text("Mã đơn hàng: ${order.orderCode?.toUpperCase() ?? 'N/A'}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Khách hàng: ${order.customerId ?? 'Khách lẻ'}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Ngày lập: ${formatDate.format(order.createdAt)}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.SizedBox(height: 30),

                pw.TableHelper.fromTextArray(
                  context: context,
                  border: pw.TableBorder.all(),
                  headerStyle: pw.TextStyle(font: boldFont, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
                  cellStyle: pw.TextStyle(font: font),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                  },
                  headers: ['Tên sản phẩm', 'SL', 'Đơn giá', 'Thành tiền'],
                  data: tableData, 
                ),

                pw.SizedBox(height: 20),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text("TỔNG CỘNG: ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16)),
                    pw.Text("${formatCurrency.format(order.totalAmount)} đ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16, color: PdfColors.red)),
                  ],
                ),

                pw.SizedBox(height: 40),
                pw.Spacer(),
                pw.Center(
                  child: pw.Text("Cảm ơn quý khách đã mua hàng!",
                      style: pw.TextStyle(font: font, color: PdfColors.grey)),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.sharePdf(
        bytes: await pdf.save(), 
        filename: 'hoadon_${order.orderCode ?? "ezbiz"}.pdf'
    );
  }

  // Hàm in hóa đơn F&B
  static Future<void> createAndShareFnbOrder(FnbOrderModel order) async {
    final pdf = pw.Document();

    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();
    final formatCurrency = NumberFormat('#,###', 'vi_VN');
    final formatDate = DateFormat('HH:mm - dd/MM/yyyy');

    final tableData = order.items.map((item) {
      return [
        item.foodItemName,
        '${item.quantity}',
        formatCurrency.format(item.price),
        formatCurrency.format(item.price * item.quantity),
      ];
    }).toList();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("EzBiz - F&B RESTAURANT", 
                        style: pw.TextStyle(font: boldFont, fontSize: 18, color: PdfColors.indigo)),
                    pw.Text("HOÁ ĐƠN F&B",
                        style: pw.TextStyle(font: boldFont, fontSize: 20)),
                  ],
                ),
                pw.Divider(thickness: 2),
                pw.SizedBox(height: 20),

                pw.Text("Mã đơn hàng: ${order.orderCode.toUpperCase()}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Bàn phục vụ: ${order.tableNo}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Khách hàng: ${order.customerId.isNotEmpty ? order.customerId : 'Khách lẻ'}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.Text("Ngày lập: ${formatDate.format(order.createdAt)}",
                    style: pw.TextStyle(font: font, fontSize: 12)),
                pw.SizedBox(height: 30),

                pw.TableHelper.fromTextArray(
                  context: context,
                  border: pw.TableBorder.all(),
                  headerStyle: pw.TextStyle(font: boldFont, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
                  cellStyle: pw.TextStyle(font: font),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                  },
                  headers: ['Tên món ăn', 'SL', 'Đơn giá', 'Thành tiền'],
                  data: tableData, 
                ),

                pw.SizedBox(height: 20),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text("TỔNG CỘNG: ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16)),
                    pw.Text("${formatCurrency.format(order.totalAmount)} đ",
                        style: pw.TextStyle(font: boldFont, fontSize: 16, color: PdfColors.red)),
                  ],
                ),

                pw.SizedBox(height: 40),
                if (order.notes.isNotEmpty)
                  pw.Text("Ghi chú: ${order.notes}",
                      style: pw.TextStyle(font: font, fontStyle: pw.FontStyle.italic)),
                pw.Spacer(),
                pw.Center(
                  child: pw.Text("Cảm ơn quý khách đã dùng bữa!",
                      style: pw.TextStyle(font: font, color: PdfColors.grey)),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.sharePdf(
        bytes: await pdf.save(), 
        filename: 'hoadon_fnb_${order.orderCode}.pdf'
    );
  }
}