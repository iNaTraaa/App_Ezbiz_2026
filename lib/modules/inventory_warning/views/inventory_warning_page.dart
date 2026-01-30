import 'package:ezbiz/modules/import_export/views/stock_transaction_page.dart';
import 'package:ezbiz/modules/inventory_warning/services/inventory_warning_service.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class InventoryWarningPage extends StatefulWidget {
  const InventoryWarningPage({super.key});

  @override
  State<InventoryWarningPage> createState() => _InventoryWarningPageState();
}

class _InventoryWarningPageState extends State<InventoryWarningPage> {
  final _service = InventoryWarningService();
  final Color _primaryColor = const Color(0xFF2211C2);
  final TextEditingController _salesThresholdController =
      TextEditingController(text: '20');

  bool _isLoading = true;
  int _selectedTab = 0;
  List<Product> _lowStockItems = [];
  List<Map<String, dynamic>> _slowMovingItems = [];
  List<Map<String, dynamic>> _allSlowMovingItems = []; // Lưu tất cả để filter
  int _salesThreshold = 20;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 100), _loadData);
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final lowStock = await _service.getLowStockProducts();
      final slowMoving = await _service.getSlowMovingProducts();

      if (mounted) {
        setState(() {
          _lowStockItems = lowStock;
          _allSlowMovingItems = slowMoving;
          _filterSlowMovingItems();
          _isLoading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }
  // Lọc sản phẩm bán chậm
  void _filterSlowMovingItems() {
    _slowMovingItems = _allSlowMovingItems
        .where((item) => (item['sales'] as int? ?? 0) < _salesThreshold)
        .toList();
  }

  void _onThresholdChanged(String value) {
    final threshold = int.tryParse(value) ?? 0;
    setState(() {
      _salesThreshold = threshold;
      _filterSlowMovingItems();
    });
  }

  @override
  void dispose() {
    _salesThresholdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Phân tích kho hàng",
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Custom Tab Bar
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                _buildTabButton(0, "Sắp hết hàng", Icons.warning_amber_rounded),
                _buildTabButton(1, "Bán chậm", Icons.trending_down),
              ],
            ),
          ),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String title, IconData icon) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 18, color: isSelected ? Colors.white : Colors.grey),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    if (_selectedTab == 0) {
      return _buildLowStockList();
    } else {
      return _buildSlowMovingList();
    }
  }

  Widget _buildLowStockList() {
    if (_lowStockItems.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.green),
            SizedBox(height: 16),
            Text("Không có sản phẩm sắp hết hàng "),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _lowStockItems.length,
        itemBuilder: (context, index) {
          final p = _lowStockItems[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              onTap: () =>
                  Get.to(() => const StockTransactionPage(), arguments: p),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child:
                      DisplayImage(imageUrl: p.imageUrl, width: 48, height: 48),
                ),
              ),
              title: Text(p.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("SKU: ${p.sku} | Tồn: ${p.stock}"),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  "Còn ${p.stock}",
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSlowMovingList() {
    return Column(
      children: [ 
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.filter_list, color: Colors.grey),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Hiển thị sản phẩm bán dưới:',
                  style: TextStyle(fontSize: 14),
                ),
              ),
              SizedBox(
                width: 80,
                child: TextField(
                  controller: _salesThresholdController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  onChanged: _onThresholdChanged,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Đếm kq
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Text(
                'Tìm thấy ${_slowMovingItems.length} sản phẩm',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
          ),
        ),
        // List
        Expanded(
          child: _slowMovingItems.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, size: 64, color: Colors.green),
                      SizedBox(height: 16),
                      Text('Không có sản phẩm nào thỏa điều kiện'),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _slowMovingItems.length,
                    itemBuilder: (context, index) {
                      final item = _slowMovingItems[index];
                      final Product? product = item['product'];
                      final String? imageUrl = item['imageUrl'];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          onTap: () {
                            if (product != null) {
                              Get.to(() => const StockTransactionPage(),
                                  arguments: product);
                            }
                          },
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: DisplayImage(
                                  imageUrl: imageUrl, width: 48, height: 48),
                            ),
                          ),
                          title: Text(
                            item['name'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                              "SKU: ${item['sku']} | Đã bán: ${item['sales']}"),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              "Bán: ${item['sales']}",
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
