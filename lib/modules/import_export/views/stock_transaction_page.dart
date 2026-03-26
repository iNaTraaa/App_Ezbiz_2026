import 'dart:io';
import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/core/utils/ocr_service.dart';
import 'package:ezbiz/core/utils/ocr_result_model.dart';
import 'package:ezbiz/core/widgets/ocr/GeminiOcrService.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:ezbiz/modules/warehouse/views/add_product.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter/services.dart'; 
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' as ex;
import 'package:image_picker/image_picker.dart';
import 'package:ezbiz/core/widgets/ocr/GeminiOcrService.dart';

class StockItem {
  final Product product;
  final TextEditingController qtyController;

  StockItem({required this.product, required this.qtyController});
}

class StockTransactionPage extends StatefulWidget {
  const StockTransactionPage({super.key});

  @override
  State<StockTransactionPage> createState() => _StockTransactionPageState();
}

class _StockTransactionPageState extends State<StockTransactionPage> {
  final ProductController _productController = ProductController();
  final TransactionController _transactionController = TransactionController();
  final TextEditingController _noteController = TextEditingController();
  final GeminiOcrService _ocrService = GeminiOcrService();

  final List<StockItem> _selectedItems = [];

  String _transactionType = 'import';
  double _totalValue = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Product) {
      _addItemToCartFromExcel(args, 1);
    }
  }

  @override
  void dispose() {
    for (var item in _selectedItems) {
      item.qtyController.dispose();
    }
    _noteController.dispose();
    _ocrService.dispose();
    super.dispose();
  }

  void _addItemToCartFromExcel(Product p, int qty) {
    int index = _selectedItems.indexWhere((item) => item.product.id == p.id);
    if (index != -1) {
      int currentQty =
          int.tryParse(_selectedItems[index].qtyController.text) ?? 0;
      _selectedItems[index].qtyController.text = (currentQty + qty).toString();
    } else {
      var controller = TextEditingController(text: qty.toString());
      controller.addListener(_calculateTotal);
      setState(() {
        _selectedItems.add(StockItem(product: p, qtyController: controller));
      });
    }
    _calculateTotal();
  }

  void _removeItem(StockItem item) {
    setState(() {
      item.qtyController.dispose();
      _selectedItems.remove(item);
    });
    _calculateTotal();
  }

  void _calculateTotal() {
    double total = 0;
    for (var item in _selectedItems) {
      int qty = int.tryParse(item.qtyController.text) ?? 0;
      total += qty * item.product.price;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _totalValue = total);
      }
    });
  }

  void _showAddOptionsSheet() {
    Get.bottomSheet(
      isScrollControlled: true,
      Container(
        constraints: BoxConstraints(
          maxHeight: Get.height * 0.8,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),
              const Text("Thêm sản phẩm vào phiếu",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF0EFFF),
                  child: Icon(Icons.list_alt_rounded, color: Color(0xFF2211C2)),
                ),
                title: const Text("Chọn từ danh sách hàng hóa",
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Chọn thủ công các món có sẵn trong kho"),
                onTap: () {
                  Get.back();
                  _showProductSelectionSheet();
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F5E9),
                  child: Icon(Icons.table_view_rounded, color: Colors.green),
                ),
                title: const Text("Nhập hàng từ file Excel",
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Tải lên danh sách hàng loạt nhanh chóng"),
                onTap: () {
                  Get.back();
                  _importFromExcel();
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFECB3),
                  child: Icon(Icons.camera_alt_rounded, color: Colors.orange),
                ),
                title: const Text("Quét hóa đơn (Máy ảnh)",
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Chụp hóa đơn mới để nhập dữ liệu"),
                onTap: () {
                  Get.back();
                  _handleOCRImport(ImageSource.camera);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE3F2FD),
                  child: Icon(Icons.photo_library_rounded, color: Colors.blue),
                ),
                title: const Text("Quét hóa đơn (Thư viện)",
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Chọn ảnh hóa đơn từ bộ sưu tập"),
                onTap: () {
                  Get.back();
                  _handleOCRImport(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleOCRImport(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: source);

    if (image == null) return;

    try {
      setState(() => _isLoading = true);

      // GỌI GEMINI THAY VÌ ML KIT
      List<OcrProductResult> scannedItems =
          await _ocrService.scanInvoiceWithGemini(File(image.path));

      if (scannedItems.isEmpty) {
        setState(() => _isLoading = false);
        Get.snackbar("Thông báo", "Không tìm thấy dữ liệu trên hóa đơn.");
        return;
      }
      List<Product> currentProducts = await _productController.products.first;
      final SupplierController _supplierController = SupplierController();

      List<Map<String, dynamic>> newProductsPending = [];
      List<String> missingExportItems = [];

      for (var item in scannedItems) {
        var matched = currentProducts.firstWhereOrNull((p) =>
            p.name.toLowerCase() == item.name.toLowerCase() ||
            (item.sku.isNotEmpty &&
                p.sku.toLowerCase() == item.sku.toLowerCase()));

        if (matched == null) {
          if (_transactionType == 'import') {
            newProductsPending.add({
              'name': item.name,
              'sku': item.sku,
              'price': item.price,
              'qty': item.quantity,
              'supplier': 'NCC Vãng Lai'
            });
          } else {
            missingExportItems.add(item.name);
          }
        } else {
          _addItemToCartFromExcel(matched, item.quantity);
        }
      }

      setState(() => _isLoading = false);

      if (missingExportItems.isNotEmpty) {
        _showMissingExportDialog(missingExportItems);
      }

      if (newProductsPending.isNotEmpty) {
        _confirmCreateNewProducts(newProductsPending, _supplierController);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi", "Không thể xử lý ảnh: $e");
    }
  }

  void _showMissingExportDialog(List<String> items) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.error_outline, color: Colors.red, size: 28),
            SizedBox(width: 10),
            Text("Lỗi: Không tìm thấy hàng",
                style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  "Các sản phẩm sau không có trong hệ thống nên không thể thực hiện Xuất kho:"),
              const SizedBox(height: 15),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: Get.height * 0.3),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text("• ${items[index]}",
                          style: const TextStyle(
                              color: Colors.red, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                  "Vui lòng tạo sản phẩm trước khi xuất hoặc kiểm tra lại hóa đơn.",
                  style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text("Đã hiểu",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  Future<void> _importFromExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );
      if (result == null) return;

      setState(() => _isLoading = true);
      var bytes = File(result.files.single.path!).readAsBytesSync();
      var excel = ex.Excel.decodeBytes(bytes);
      List<Product> currentProducts = await _productController.products.first;
      final SupplierController _supplierController = SupplierController();
      List<Map<String, dynamic>> newProductsPending = [];
      List<String> failedExports = [];

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table]!;
        if (sheet.maxRows < 1) continue;
        int colName = -1,
            colQty = -1,
            colSupplier = -1,
            colSku = -1,
            colPrice = -1;
        var headerRow = sheet.rows[0];
        for (int i = 0; i < headerRow.length; i++) {
          String cellVal =
              headerRow[i]?.value?.toString().toLowerCase().trim() ?? "";
          if (cellVal.contains("tên") || cellVal.contains("product"))
            colName = i;
          if (cellVal.contains("lượng") ||
              cellVal.contains("qty") ||
              cellVal.contains("sl")) colQty = i;
          if (cellVal.contains("cung cấp") ||
              cellVal.contains("ncc") ||
              cellVal.contains("supplier")) colSupplier = i;
          if (cellVal.contains("sku") || cellVal.contains("mã")) colSku = i;
          if (cellVal.contains("giá") || cellVal.contains("price"))
            colPrice = i;
        }

        if (colName == -1 || colQty == -1) {
          Get.snackbar(
              "Lỗi file", "Không tìm thấy cột 'Tên sản phẩm' hoặc 'Số lượng'");
          setState(() => _isLoading = false);
          return;
        }

        for (int i = 1; i < sheet.maxRows; i++) {
          var row = sheet.rows[i];
          if (row.isEmpty || row[colName] == null) continue;
          String name = row[colName]?.value?.toString().trim() ?? "";
          int qty = int.tryParse(row[colQty]
                      ?.value
                      ?.toString()
                      .replaceAll(RegExp(r'\.0$'), '') ??
                  "0") ??
              0;
          String supplier = colSupplier != -1
              ? (row[colSupplier]?.value?.toString().trim() ?? "NCC Vãng Lai")
              : "NCC Vãng Lai";
          String sku =
              colSku != -1 ? (row[colSku]?.value?.toString().trim() ?? "") : "";
          double price = colPrice != -1
              ? (double.tryParse(row[colPrice]?.value?.toString() ?? "0") ??
                  0.0)
              : 0.0;

          if (name.isNotEmpty && qty > 0) {
            var matchedProduct = currentProducts.firstWhereOrNull((p) =>
                (p.sku.toLowerCase() == name.toLowerCase()) ||
                (p.name.toLowerCase() == name.toLowerCase()) ||
                (sku.isNotEmpty && p.sku.toLowerCase() == sku.toLowerCase()));

            if (matchedProduct == null) {
              if (_transactionType == 'export')
                failedExports.add(name);
              else
                newProductsPending.add({
                  'name': name,
                  'supplier': supplier,
                  'sku': sku,
                  'price': price,
                  'qty': qty
                });
            } else {
              await _supplierController.findOrCreateSupplier(supplier);
              if (price > 0 &&
                  matchedProduct.price != price &&
                  _transactionType == 'import') {
                matchedProduct.price = price;
                await _productController.updateProduct(matchedProduct);
              }
              _addItemToCartFromExcel(matchedProduct, qty);
            }
          }
        }
      }
      setState(() => _isLoading = false);
      if (failedExports.isNotEmpty) {
        _showMissingExportDialog(failedExports);
      }
      if (newProductsPending.isNotEmpty)
        _confirmCreateNewProducts(newProductsPending, _supplierController);
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi", "Lỗi xử lý: $e");
    }
  }

  void _confirmCreateNewProducts(List<Map<String, dynamic>> pendingList,
      SupplierController supplierController) {
    List<int> selectedIndices = List.generate(pendingList.length, (i) => i);

    Get.dialog(
      StatefulBuilder(builder: (context, setDialogState) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          title: Row(
            children: [
              Expanded(
                child: Text("Phát hiện ${pendingList.length} hàng mới",
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Chọn các sản phẩm muốn tạo nhanh vào kho hàng:"),
                const SizedBox(height: 15),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: Get.height * 0.4),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: pendingList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = pendingList[index];
                      final isSelected = selectedIndices.contains(index);

                      return InkWell(
                        onTap: () {
                          setDialogState(() {
                            if (isSelected) {
                              selectedIndices.remove(index);
                            } else {
                              selectedIndices.add(index);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFF0EFFF)
                                : Colors.grey[50],
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF2211C2)
                                  : Colors.grey.shade200,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? const Color(0xFF2211C2)
                                      : Colors.white,
                                  border: Border.all(
                                      color: const Color(0xFF2211C2)),
                                ),
                                child: isSelected
                                    ? const Icon(Icons.check,
                                        color: Colors.white, size: 14)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item['name'],
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14)),
                                    const SizedBox(height: 4),
                                    Text(
                                      "Mã: ${item['sku'].isEmpty ? 'Tự tạo' : item['sku']}",
                                      style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 12),
                                    ),
                                    Text(
                                      "Giá: ${CurrencyFormat.format(item['price'])} | NCC: ${item['supplier']}",
                                      style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(10, 0, 10, 15),
          actions: [
            TextButton(
                onPressed: () => Get.back(),
                child:
                    const Text("Bỏ qua", style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: selectedIndices.isEmpty
                  ? null
                  : () async {
                      Get.back();
                      setState(() => _isLoading = true);
                      for (int idx in selectedIndices) {
                        var item = pendingList[idx];
                        await supplierController
                            .findOrCreateSupplier(item['supplier']);
                        Product newP =
                            await _productController.createQuickProduct(
                                name: item['name'],
                                supplierName: item['supplier'],
                                sku: item['sku'],
                                price: item['price']);
                        _addItemToCartFromExcel(newP, item['qty']);
                      }
                      setState(() => _isLoading = false);
                      Get.snackbar("Thành công",
                          "Đã tạo mới ${selectedIndices.length} sản phẩm.",
                          backgroundColor: Colors.green,
                          colorText: Colors.white);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2211C2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
              ),
              child: const Text("Tạo ngay"),
            )
          ],
        );
      }),
      barrierDismissible: false,
    );
  }

  void _handleConfirm() async {
    if (_selectedItems.isEmpty) return;
    for (var item in _selectedItems) {
      int qty = int.tryParse(item.qtyController.text) ?? 0;
      if (qty <= 0) return;
      if (_transactionType == 'export' && qty > item.product.stock) {
        Get.snackbar("Lỗi", "Kho không đủ ${item.product.name}",
            backgroundColor: Colors.redAccent, colorText: Colors.white);
        return;
      }
    }
    setState(() => _isLoading = true);
    try {
      String timeStr = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
      String finalNote = _noteController.text.isEmpty
          ? "${_transactionType == 'import' ? 'Nhập hàng' : 'Xuất hàng'} - $timeStr"
          : _noteController.text;
      for (var item in _selectedItems) {
        int qty = int.tryParse(item.qtyController.text) ?? 0;
        await _transactionController.processStockChange(
            product: item.product,
            quantity: qty,
            type: _transactionType,
            note: finalNote);
      }
      Get.back();
    } catch (e) {
      Get.snackbar("Lỗi", "Giao dịch thất bại: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black),
            onPressed: () => Get.back()),
        title: Text(
            _transactionType == 'import'
                ? "Tạo Phiếu Nhập Kho"
                : "Tạo Phiếu Xuất Kho",
            style: const TextStyle(
                color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2211C2)))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTypeSelector(),
                        const SizedBox(height: 30),
                        _buildSectionTitle("Danh sách sản phẩm"),
                        _buildSelectedItemsList(),
                        const SizedBox(height: 25),
                        _buildSectionTitle("Thông tin chung"),
                        _buildInputGroup([
                          _buildTextField(
                              _noteController, "Ghi chú cho toàn bộ phiếu..."),
                        ]),
                      ],
                    ),
                  ),
                ),
                _buildBottomPanel(),
              ],
            ),
    );
  }

  Widget _buildSelectedItemsList() {
    if (_selectedItems.isEmpty) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _showAddOptionsSheet,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F4F6),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.grey.shade300, width: 1),
            ),
            child: Column(
              children: const [
                Icon(Icons.add_circle_outline_rounded,
                    color: Color(0xFF2211C2), size: 50),
                SizedBox(height: 12),
                Text("Phiếu đang trống",
                    style: TextStyle(
                        color: Colors.black87,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text("Chạm để chọn sản phẩm hoặc nhập từ Excel/AI",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _selectedItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = _selectedItems[index];
            return Dismissible(
              key: Key(item.product.id),
              direction: DismissDirection.endToStart,
              onDismissed: (direction) => _removeItem(item),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(15)),
                child: const Icon(Icons.delete_outline,
                    color: Colors.white, size: 30),
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2))
                  ],
                  border: Border.all(color: Colors.grey.shade100),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: DisplayImage(
                          imageUrl: item.product.imageUrl,
                          width: 50,
                          height: 50),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14)),
                          Text(
                              "Tồn: ${item.product.stock} | ${CurrencyFormat.format(item.product.price)}",
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 11)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 70,
                      child: TextField(
                        controller: item.qtyController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 8),
                          filled: true,
                          fillColor: const Color(0xFFF2F0F5),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        // --- UI MỚI ĐÃ ĐƯỢC TÍCH HỢP TẠI ĐÂY ---
        _buildActionGrid(),
      ],
    );
  }

  // Hàm vẽ thanh công cụ 4 tính năng
  Widget _buildActionGrid() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _quickActionItem(
              Icons.list_alt_rounded,
              "Danh sách",
              const Color(0xFFF0EFFF),
              const Color(0xFF2211C2),
              _showProductSelectionSheet),
          _quickActionItem(Icons.table_view_rounded, "Excel",
              const Color(0xFFE8F5E9), Colors.green, _importFromExcel),
          _quickActionItem(
              Icons.camera_alt_rounded,
              "Máy ảnh",
              const Color(0xFFFFECB3),
              Colors.orange,
              () => _handleOCRImport(ImageSource.camera)),
          _quickActionItem(
              Icons.photo_library_rounded,
              "Thư viện",
              const Color(0xFFE3F2FD),
              Colors.blue,
              () => _handleOCRImport(ImageSource.gallery)),
        ],
      ),
    );
  }

  // Widget con cho từng nút Icon + Nhãn
  Widget _quickActionItem(IconData icon, String label, Color bgColor,
      Color iconColor, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: iconColor.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Icon(icon, color: iconColor, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -5))
          ],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text("Tổng (${_selectedItems.length} món):",
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey)),
              Text(CurrencyFormat.format(_totalValue),
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _transactionType == 'import'
                          ? Colors.green
                          : Colors.orange))
            ]),
            const SizedBox(height: 15),
            SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                    onPressed: _handleConfirm,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _transactionType == 'import'
                            ? Colors.green
                            : Colors.orange,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15))),
                    child: Text(
                        _transactionType == 'import'
                            ? "Xác nhận nhập kho"
                            : "Xác nhận xuất kho",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)))),
          ],
        ),
      ),
    );
  }

  void _showProductSelectionSheet() async {
    final allProducts = await _productController.products.first;
    List<Product> filteredProducts = allProducts;
    final TextEditingController searchController = TextEditingController();
    Set<String> tempSelectedIds =
        _selectedItems.map((item) => item.product.id).toSet();
    Get.bottomSheet(
      isScrollControlled: true,
      StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85),
            decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text("Chọn sản phẩm",
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 15),
                      TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                            hintText: "Tìm tên hoặc SKU...",
                            prefixIcon: const Icon(Icons.search,
                                color: Color(0xFF2211C2)),
                            filled: true,
                            fillColor: Colors.grey[100],
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none)),
                        onChanged: (value) {
                          setSheetState(() {
                            filteredProducts = allProducts
                                .where((p) =>
                                    p.name
                                        .toLowerCase()
                                        .contains(value.toLowerCase()) ||
                                    (p.sku ?? "")
                                        .toLowerCase()
                                        .contains(value.toLowerCase()))
                                .toList();
                          });
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                    child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        children: filteredProducts.map((p) {
                          bool isChecked = tempSelectedIds.contains(p.id);
                          return CheckboxListTile(
                              value: isChecked,
                              activeColor: const Color(0xFF2211C2),
                              onChanged: (val) => setSheetState(() =>
                                  val == true
                                      ? tempSelectedIds.add(p.id)
                                      : tempSelectedIds.remove(p.id)),
                              secondary: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: DisplayImage(
                                      imageUrl: p.imageUrl,
                                      width: 45,
                                      height: 45)),
                              title: Text(p.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  "Tồn: ${p.stock} | ${CurrencyFormat.format(p.price)}"));
                        }).toList())),
                Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _selectedItems.removeWhere((item) =>
                                    !tempSelectedIds.contains(item.product.id));
                                for (var id in tempSelectedIds) {
                                  if (!_selectedItems
                                      .any((item) => item.product.id == id)) {
                                    Product p = allProducts
                                        .firstWhere((p) => p.id == id);
                                    var ctrl = TextEditingController(text: "1");
                                    ctrl.addListener(_calculateTotal);
                                    _selectedItems.add(StockItem(
                                        product: p, qtyController: ctrl));
                                  }
                                }
                              });
                              _calculateTotal();
                              Get.back();
                            },
                            style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2211C2),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12))),
                            child: Text(
                                "Xác nhận (${tempSelectedIds.length} món)",
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))))),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Row(children: [
      _typeButton("Nhập kho", 'import', Colors.green),
      const SizedBox(width: 15),
      _typeButton("Xuất kho", 'export', Colors.orange)
    ]);
  }

  Widget _typeButton(String label, String type, Color color) {
    bool isSelected = _transactionType == type;
    return Expanded(
        child: GestureDetector(
            onTap: () => setState(() => _transactionType = type),
            child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: isSelected ? color : const Color(0xFFF2F0F5),
                    borderRadius: BorderRadius.circular(15)),
                child: Text(label,
                    style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey,
                        fontWeight: FontWeight.bold)))));
  }

  Widget _buildSectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)));
  Widget _buildInputGroup(List<Widget> children) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: const Color(0xFFF2F0F5),
          borderRadius: BorderRadius.circular(20)),
      child: Column(children: children));
  Widget _buildTextField(TextEditingController controller, String hint) =>
      TextField(
          controller: controller,
          maxLines: 2,
          decoration: InputDecoration(
              hintText: hint,
              fillColor: Colors.white,
              filled: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none)));
}
