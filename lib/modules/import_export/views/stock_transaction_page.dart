import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:ezbiz/modules/warehouse/views/add_product.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class StockTransactionPage extends StatefulWidget {
  const StockTransactionPage({super.key});

  @override
  State<StockTransactionPage> createState() => _StockTransactionPageState();
}

class _StockTransactionPageState extends State<StockTransactionPage> {
  final ProductController _productController = ProductController();
  final TransactionController _transactionController = TransactionController();
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  Product? _selectedProduct;
  String _transactionType = 'import';
  double _totalValue = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Tự động fill sản phẩm nếu được truyền từ trang khác
    final args = Get.arguments;
    if (args is Product) {
      _selectedProduct = args;
    }
  }

  // Logic tính toán tiền
  void _calculateTotal(String value) {
    int qty = int.tryParse(value) ?? 0;
    if (_selectedProduct != null) {
      setState(() {
        _totalValue = qty * _selectedProduct!.price;
      });
    }
  }

  // Logic xử lý lưu giao dịch
  void _handleConfirm() async {
    if (_selectedProduct == null) {
      Get.snackbar("Lỗi", "Vui lòng chọn sản phẩm",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    int qty = int.tryParse(_qtyController.text) ?? 0;
    if (qty <= 0) {
      Get.snackbar("Lỗi", "Số lượng phải lớn hơn 0",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    // Kiểm tra tồn kho nếu là xuất
    if (_transactionType == 'export' && qty > _selectedProduct!.stock) {
      Get.snackbar(
          "Lỗi", "Kho không đủ hàng (Hiện có: ${_selectedProduct!.stock})",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Gọi controller để thực hiện batch update
      await _transactionController.processStockChange(
        product: _selectedProduct!,
        quantity: qty,
        type: _transactionType,
        note: _noteController.text,
      );

      // Thành công => xóa form và quay lại
      _qtyController.clear();
      _noteController.clear();

      Get.back();
      Get.snackbar("Thành công",
          "${_transactionType == 'import' ? 'Nhập' : 'Xuất'} kho thành công",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar("Lỗi hệ thống", "Giao dịch thất bại: $e",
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
          onPressed: () => Get.back(),
        ),
        title: const Text("Nhập Xuất Kho",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Chọn loại dịch vụ
                  _buildTypeSelector(),
                  const SizedBox(height: 30),

                  // Chọn sản phẩm
                  _buildSectionTitle("Sản phẩm"),
                  _buildProductPicker(),
                  const SizedBox(height: 25),

                  // Nhập số lượng và ghi chú
                  _buildSectionTitle("Thông tin chi tiết"),
                  _buildInputGroup([
                    _buildQuantityField(),
                    _buildTextField(_noteController, "Ghi chú"),
                  ]),
                  const SizedBox(height: 30),

                  // Tính tiền
                  _buildSummaryCard(),
                  const SizedBox(height: 40),

                  // Button xác nhận
                  _buildConfirmButton(),
                ],
              ),
            ),
    );
  }

  // Widgets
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
            borderRadius: BorderRadius.circular(15),
          ),
          child: Text(label,
              style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey,
                  fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  Widget _buildProductPicker() {
    return GestureDetector(
      onTap: _showProductSelectionSheet,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: const Color(0xFFF2F0F5),
            borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            if (_selectedProduct != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: DisplayImage(
                    imageUrl: _selectedProduct!.imageUrl,
                    width: 50,
                    height: 50),
              )
            else
              const Icon(Icons.inventory_2_outlined,
                  color: Colors.grey, size: 40),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_selectedProduct?.name ?? "Chưa chọn sản phẩm",
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  if (_selectedProduct != null)
                    Text("Tồn kho hiện tại: ${_selectedProduct!.stock}",
                        style:
                            const TextStyle(color: Colors.blue, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.search, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildQuantityField() {
    return TextField(
      controller: _qtyController,
      keyboardType: TextInputType.number,
      onChanged: _calculateTotal,
      decoration: InputDecoration(
        hintText: "Số lượng",
        prefixIcon: const Icon(Icons.edit_calendar_outlined),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _transactionType == 'import'
            ? Colors.green.shade50
            : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: _transactionType == 'import'
                ? Colors.green.shade100
                : Colors.orange.shade100),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("Tổng giá trị:",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          Text(CurrencyFormat.format(_totalValue),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _transactionType == 'import'
                      ? Colors.green
                      : Colors.orange)),
        ],
      ),
    );
  }

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: _handleConfirm,
        style: ElevatedButton.styleFrom(
          // Thay đổi màu sắc dựa trên loại giao dịch
          backgroundColor:
              _transactionType == 'import' ? Colors.green : Colors.orange,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 2,
        ),
        child: Text(
          _transactionType == 'import'
              ? "Xác nhận nhập kho"
              : "Xác nhận xuất kho",
          style: const TextStyle(
              color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // Chọn sản phẩm
  void _showProductSelectionSheet() async {
    // Lấy toàn bộ danh sách sản phẩm một lần duy nhất khi mở sheet
    final allProducts = await _productController.products.first;

    // Danh sách hiển thị sau khi lọc
    List filteredProducts = allProducts;
    final TextEditingController searchController = TextEditingController();

    Get.bottomSheet(
      isScrollControlled: true, // Cho phép sheet cao để dễ tìm kiếm
      StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height *
                  0.8, // Cao tối đa 80% màn hình
            ),
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Chọn sản phẩm",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 15),

                // Thanh tìm kiếm
                TextField(
                  controller: searchController,
                  autofocus: true, // Tự động hiện bàn phím khi mở
                  decoration: InputDecoration(
                    hintText: "Tìm theo tên hoặc mã SKU...",
                    prefixIcon:
                        const Icon(Icons.search, color: Color(0xFF2211C2)),
                    suffixIcon: searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              searchController.clear();
                              setSheetState(() {
                                filteredProducts = allProducts;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (value) {
                    // Cập nhật danh sách lọc ngay khi gõ phím
                    setSheetState(() {
                      filteredProducts = allProducts.where((p) {
                        final nameMatch =
                            p.name.toLowerCase().contains(value.toLowerCase());
                        final skuMatch = (p.sku ?? "")
                            .toLowerCase()
                            .contains(value.toLowerCase());
                        return nameMatch || skuMatch;
                      }).toList();
                    });
                  },
                ),
                const SizedBox(height: 15),

                // Danh sách sản phẩm
                Expanded(
                  child: ListView(
                    children: [
                      if (filteredProducts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                              child: Text("Không tìm thấy sản phẩm nào")),
                        ),

                      ...filteredProducts
                          .map((p) => ListTile(
                                leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: DisplayImage(
                                        imageUrl: p.imageUrl,
                                        width: 40,
                                        height: 40)),
                                title: Text(p.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                    "Giá: ${CurrencyFormat.format(p.price)} - Tồn: ${p.stock}"),
                                onTap: () {
                                  setState(() {
                                    _selectedProduct = p;
                                    _calculateTotal(_qtyController.text);
                                  });
                                  Get.back();
                                },
                              ))
                          .toList(),

                      const Divider(),

                      // Button thêm sản phẩm mới
                      ListTile(
                        leading: const Icon(Icons.add_circle_outline,
                            color: Color(0xFF2211C2), size: 30),
                        title: const Text("Thêm sản phẩm mới hoàn toàn",
                            style: TextStyle(
                                color: Color(0xFF2211C2),
                                fontWeight: FontWeight.bold)),
                        subtitle: const Text(
                            "Dành cho hàng mới về chưa có trong kho"),
                        onTap: () {
                          Get.back();
                          Get.to(() => const AddProductPage());
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Các widget phụ trợ khác
  Widget _buildSectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)));
  Widget _buildInputGroup(List<Widget> children) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: const Color(0xFFF2F0F5),
          borderRadius: BorderRadius.circular(25)),
      child: Column(children: children));
  Widget _buildTextField(TextEditingController controller, String hint) =>
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: TextField(
              controller: controller,
              decoration: InputDecoration(
                  hintText: hint,
                  fillColor: Colors.white,
                  filled: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none))));
}
