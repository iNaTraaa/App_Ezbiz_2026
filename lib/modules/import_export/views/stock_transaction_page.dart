import 'dart:io';
import 'package:ezbiz/core/utils/currency_format.dart';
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

  final List<StockItem> _selectedItems = [];

  String _transactionType = 'import';
  double _totalValue = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Product) {
      _addItemToCart(args);
    }
  }

  @override
  void dispose() {
    for (var item in _selectedItems) {
      item.qtyController.dispose();
    }
    _noteController.dispose();
    super.dispose();
  }

  void _addItemToCart(Product p) {
    bool exists = _selectedItems.any((item) => item.product.id == p.id);
    if (exists) return;

    var controller = TextEditingController(text: "1");
    controller.addListener(_calculateTotal);

    setState(() {
      _selectedItems.add(StockItem(product: p, qtyController: controller));
    });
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

  Future<void> _importFromExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null) {
        setState(() => _isLoading = true);

        var bytes = File(result.files.single.path!).readAsBytesSync();
        var excel = ex.Excel.decodeBytes(bytes);
        final allProducts = await _productController.products.first;

        int successCount = 0;
        int failCount = 0;

        for (var table in excel.tables.keys) {
          var sheet = excel.tables[table]!;
          for (int i = 1; i < sheet.maxRows; i++) {
            var row = sheet.rows[i];
            if (row.isEmpty) continue;

            String identify = row[0]?.value?.toString().trim() ?? "";
            String qtyString =
                row[1]?.value?.toString().replaceAll(RegExp(r'\.0$'), '') ??
                    "0";
            int qty = int.tryParse(qtyString) ?? 0;

            if (identify.isNotEmpty && qty > 0) {
              var matchedProduct = allProducts.firstWhereOrNull((p) =>
                  (p.sku?.toLowerCase() == identify.toLowerCase()) ||
                  (p.name.toLowerCase() == identify.toLowerCase()));

              if (matchedProduct != null) {
                bool exists = _selectedItems
                    .any((item) => item.product.id == matchedProduct.id);
                if (!exists) {
                  var controller = TextEditingController(text: qty.toString());
                  controller.addListener(_calculateTotal);
                  _selectedItems.add(StockItem(
                      product: matchedProduct, qtyController: controller));
                  successCount++;
                } else {
                  // Cập nhật số lượng nếu đã tồn tại trong danh sách
                  var existingItem = _selectedItems.firstWhere(
                      (item) => item.product.id == matchedProduct.id);
                  int currentQty =
                      int.tryParse(existingItem.qtyController.text) ?? 0;
                  existingItem.qtyController.text =
                      (currentQty + qty).toString();
                  successCount++;
                }
              } else {
                failCount++;
              }
            }
          }
        }
        _calculateTotal();
        setState(() => _isLoading = false);

        Get.snackbar(
          "Hoàn tất",
          "Đã thêm $successCount món từ Excel.${failCount > 0 ? '\nBỏ qua $failCount món không có trong kho.' : ''}",
          backgroundColor: successCount > 0 ? Colors.green : Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi", "Không thể đọc file: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  void _handleConfirm() async {
    if (_selectedItems.isEmpty) {
      Get.snackbar("Lỗi", "Phiếu đang trống",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    for (var item in _selectedItems) {
      int qty = int.tryParse(item.qtyController.text) ?? 0;
      if (qty <= 0) {
        Get.snackbar("Lỗi", "Số lượng ${item.product.name} không hợp lệ",
            backgroundColor: Colors.orange, colorText: Colors.white);
        return;
      }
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
          note: finalNote,
        );
      }

      Get.back();
      Get.snackbar("Thành công", "Đã lưu phiếu giao dịch",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Giao dịch thất bại: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildSectionTitle("Danh sách sản phẩm"),
                            // Nút Excel thu nhỏ cạnh tiêu đề
                            // if (_selectedItems.isNotEmpty)
                            //   IconButton(
                            //     onPressed: _importFromExcel,
                            //     icon: const Icon(Icons.table_view_rounded,
                            //         color: Colors.green),
                            //     tooltip: "Thêm từ Excel",
                            //   ),
                          ],
                        ),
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
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F4F6),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.grey.shade300, width: 1),
          ),
          child: Column(
            children: [
              const Icon(Icons.inventory_2_outlined,
                  color: Colors.grey, size: 50),
              const SizedBox(height: 12),
              const Text("Phiếu đang trống",
                  style: TextStyle(
                      color: Colors.grey,
                      fontSize: 18,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _showProductSelectionSheet,
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text("Chọn sản phẩm"),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2211C2),
                        foregroundColor: Colors.white),
                  ),
                  const SizedBox(width: 5),
                  OutlinedButton.icon(
                    onPressed: _importFromExcel,
                    icon: const Icon(Icons.file_upload_outlined, size: 18),
                    label: const Text("Từ Excel"),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.green,
                        side: const BorderSide(color: Colors.green)),
                  ),
                ],
              )
            ],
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
        const SizedBox(height: 15),

        // Hàng chứa 2 nút bấm: Thủ công & Excel
        Row(
          children: [
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                onPressed: _showProductSelectionSheet,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text("Chọn thêm"),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  foregroundColor: const Color(0xFF2211C2),
                  side: const BorderSide(color: Color(0xFF2211C2)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 1,
              child: OutlinedButton.icon(
                onPressed: _importFromExcel,
                icon: const Icon(Icons.table_view_rounded),
                label: const Text("Excel"),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  foregroundColor: Colors.green,
                  side: const BorderSide(color: Colors.green),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                ),
              ),
            ),
          ],
        ),
      ],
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
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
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
                            : Colors.orange)),
              ],
            ),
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
                      borderRadius: BorderRadius.circular(15)),
                ),
                child: Text(
                  _transactionType == 'import'
                      ? "Xác nhận nhập kho"
                      : "Xác nhận xuất kho",
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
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
                              borderSide: BorderSide.none),
                        ),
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
                        onChanged: (val) => setSheetState(() => val == true
                            ? tempSelectedIds.add(p.id)
                            : tempSelectedIds.remove(p.id)),
                        secondary: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: DisplayImage(
                                imageUrl: p.imageUrl, width: 45, height: 45)),
                        title: Text(p.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            "Tồn: ${p.stock} | ${CurrencyFormat.format(p.price)}"),
                      );
                    }).toList(),
                  ),
                ),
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
                              Product p =
                                  allProducts.firstWhere((p) => p.id == id);
                              var ctrl = TextEditingController(text: "1");
                              ctrl.addListener(_calculateTotal);
                              _selectedItems.add(
                                  StockItem(product: p, qtyController: ctrl));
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
                      child: Text("Xác nhận (${tempSelectedIds.length} món)",
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Row(
      children: [
        _typeButton("Nhập kho", 'import', Colors.green),
        const SizedBox(width: 15),
        _typeButton("Xuất kho", 'export', Colors.orange),
      ],
    );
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
                  fontWeight: FontWeight.bold)),
        ),
      ),
    );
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
