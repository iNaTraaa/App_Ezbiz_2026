import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/analysis/models/product_compare_price_model.dart';
import 'package:ezbiz/modules/analysis/widgets/product_compare_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AllPriceRecommendationsPage extends StatefulWidget {
  const AllPriceRecommendationsPage({super.key});

  @override
  State<AllPriceRecommendationsPage> createState() => _AllPriceRecommendationsPageState();
}

class _AllPriceRecommendationsPageState extends State<AllPriceRecommendationsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  String _selectedActionFilter = "ALL"; // ALL, UP, DOWN, STABLE, SET_NEW

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4F8),
      appBar: AppBar(
        title: const Text(
          "Tất cả khuyến nghị giá",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          // Search & Filter Panel
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Tìm kiếm sản phẩm...",
                    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, color: Colors.grey),
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _searchQuery = "";
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F4F8),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val.trim().toLowerCase();
                    });
                  },
                ),
                const SizedBox(height: 12),
                // Horizontal Filters
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip("Tất cả", "ALL"),
                      const SizedBox(width: 8),
                      _buildFilterChip("Đề xuất tăng", "UP", activeColor: Colors.orange),
                      const SizedBox(width: 8),
                      _buildFilterChip("Đề xuất giảm", "DOWN", activeColor: Colors.blue),
                      const SizedBox(width: 8),
                      _buildFilterChip("Giá tối ưu", "STABLE", activeColor: Colors.green),
                      const SizedBox(width: 8),
                      _buildFilterChip("Sản phẩm mới", "SET_NEW", activeColor: Colors.purple),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Content List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('product_compare_prices')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      "Không thể tải dữ liệu so sánh giá",
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "Không có dữ liệu khuyến nghị giá",
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

                // Map & Filter products
                List<ProductComparePriceModel> products = docs
                    .map((doc) => ProductComparePriceModel.fromMap(
                          doc.data() as Map<String, dynamic>,
                          doc.id,
                        ))
                    .where((product) {
                      // Filter by action
                      if (_selectedActionFilter != "ALL" &&
                          product.action.toUpperCase() != _selectedActionFilter) {
                        return false;
                      }
                      // Filter by search query
                      if (_searchQuery.isNotEmpty &&
                          !product.productName.toLowerCase().contains(_searchQuery)) {
                        return false;
                      }
                      return true;
                    })
                    .toList();

                if (products.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            "Không tìm thấy sản phẩm phù hợp",
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            "Hãy thử điều chỉnh từ khóa tìm kiếm hoặc bộ lọc.",
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    return ProductCompareCard(
                      product: products[index],
                      format: currencyFormat,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, {Color? activeColor}) {
    final isSelected = _selectedActionFilter == value;
    final primaryColor = const Color(0xFF2211C2);
    final themeColor = activeColor ?? primaryColor;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.white : Colors.black87,
        ),
      ),
      selected: isSelected,
      selectedColor: themeColor,
      backgroundColor: const Color(0xFFF1F4F8),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedActionFilter = value;
          });
        }
      },
    );
  }
}
