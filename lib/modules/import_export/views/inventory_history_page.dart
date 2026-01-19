import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/views/stock_transaction_page.dart';
import 'package:ezbiz/modules/import_export/views/transaction_detail_page.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// Enum để quản lý các loại lọc nhanh
enum TimeFilter { today, last7Days, lastMonth, custom }

class InventoryHistoryPage extends StatefulWidget {
  const InventoryHistoryPage({super.key});

  @override
  State<InventoryHistoryPage> createState() => _InventoryHistoryPageState();
}

class _InventoryHistoryPageState extends State<InventoryHistoryPage> {
  TimeFilter _currentFilter = TimeFilter.today; // Mcawj định lọc theo hôm nay
  DateTimeRange? _selectedDateRange;
  final Color primaryColor = const Color(0xFF2211C2);
  final currencyFormat = NumberFormat('#,###', 'vi_VN');

  // Hàm tính toán khoảng thời gian dựa trên filter
  DateTimeRange _getEffectiveRange() {
    DateTime now = DateTime.now();
    switch (_currentFilter) {
      case TimeFilter.today:
        return DateTimeRange(
          start: DateTime(now.year, now.month, now.day),
          end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        );
      case TimeFilter.last7Days:
        return DateTimeRange(
          start: now.subtract(const Duration(days: 7)),
          end: now,
        );
      case TimeFilter.lastMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month - 1, now.day),
          end: now,
        );
      case TimeFilter.custom:
        return _selectedDateRange ??
            DateTimeRange(
                start: now.subtract(const Duration(days: 30)), end: now);
    }
  }

  // Hàm chọn khoảng ngày tùy chỉnh của bạn
  Future<void> _selectDateRange(BuildContext context) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
      initialDateRange: _selectedDateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _currentFilter = TimeFilter.custom;
        _selectedDateRange = picked;
      });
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
        title: const Text(
          "Lịch Sử Nhập/Xuất Kho",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          if (_currentFilter == TimeFilter.custom)
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.grey),
              onPressed: () => setState(() {
                _currentFilter = TimeFilter.today;
                _selectedDateRange = null;
              }),
            )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryColor,
        onPressed: () => Get.to(() => const StockTransactionPage()),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      body: Column(
        children: [
          //  Thanh lọc nhanh
          _buildQuickFilterRow(),

          // Thanh hiển thị ngày tùy chỉnh
          if (_currentFilter == TimeFilter.custom) _buildFilterBar(),

          Expanded(
            child: StreamBuilder<List<InventoryTransaction>>(
              stream: TransactionController().transactionHistory,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("Chưa có lịch sử giao dịch nào."));
                }

                // Lọc danh sách theo thời gian
                final range = _getEffectiveRange();
                final List<InventoryTransaction> allData = snapshot.data!;
                final List<InventoryTransaction> filteredTransactions =
                    allData.where((trans) {
                  final date = trans.timestamp;
                  return date.isAfter(
                          range.start.subtract(const Duration(seconds: 1))) &&
                      date.isBefore(range.end.add(const Duration(seconds: 1)));
                }).toList();

                // Tính tổng tiền Nhập/Xuất
                double totalIn = filteredTransactions
                    .where((t) => t.type == 'import')
                    .fold(0, (sum, item) => sum + item.totalValue);
                double totalOut = filteredTransactions
                    .where((t) => t.type == 'export')
                    .fold(0, (sum, item) => sum + item.totalValue);

                return Column(
                  children: [
                    // Thẻ tổng kết giá trị Nhập/Xuất
                    _buildSummaryCard(totalIn, totalOut),

                    Expanded(
                      child: filteredTransactions.isEmpty
                          ? const Center(
                              child: Text(
                                  "Không có giao dịch trong thời gian này."))
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                              itemCount: filteredTransactions.length,
                              itemBuilder: (context, index) {
                                final trans = filteredTransactions[index];
                                return GestureDetector(
                                  onTap: () => Get.to(() =>
                                      TransactionDetailPage(
                                          transaction: trans)),
                                  child: _buildHistoryCard(trans),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Widget Thanh chọn nhanh thời gian
  Widget _buildQuickFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _filterChip("Hôm nay", TimeFilter.today),
          _filterChip("7 ngày", TimeFilter.last7Days),
          _filterChip("1 tháng", TimeFilter.lastMonth),
          _filterChip(_selectedDateRange != null ? "Tùy chọn " : "Chọn ngày",
              TimeFilter.custom,
              isAction: true),
        ],
      ),
    );
  }

  Widget _filterChip(String label, TimeFilter filter, {bool isAction = false}) {
    bool isSelected = _currentFilter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label,
            style: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontSize: 12)),
        selected: isSelected,
        selectedColor: primaryColor,
        backgroundColor: const Color(0xFFF2F0F5),
        onSelected: (val) {
          if (isAction) {
            _selectDateRange(context);
          } else {
            setState(() {
              _currentFilter = filter;
              _selectedDateRange = null;
            });
          }
        },
      ),
    );
  }

  // Widget Thẻ tổng kết Nhập/Xuất
  Widget _buildSummaryCard(double tin, double tout) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          _summaryItem("TỔNG NHẬP", tin, Colors.green),
          Container(width: 1, height: 30, color: Colors.grey.shade200),
          _summaryItem("TỔNG XUẤT", tout, Colors.orange),
        ],
      ),
    );
  }

  Widget _summaryItem(String title, double value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 10,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text("${currencyFormat.format(value)}đ",
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  // Thanh hiển thị ngày tùy chỉnh
  Widget _buildFilterBar() {
    String dateText = "Tất cả thời gian";
    if (_selectedDateRange != null) {
      dateText =
          "${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}";
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () => _selectDateRange(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F0F5),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: primaryColor, width: 1),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_outlined,
                  size: 18, color: primaryColor),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(dateText,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primaryColor))),
              const Icon(Icons.arrow_drop_down, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  // Thẻ lịch sử giao dịch
  Widget _buildHistoryCard(InventoryTransaction trans) {
    bool isImport = trans.type == 'import';
    bool isEZOrder = trans.id.startsWith("EZ") || trans.note.contains("EZ");
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF9EFFF),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        children: [
          _buildInfoRow("Sản phẩm:", trans.productName, isBold: true),
          const SizedBox(height: 8),
          _buildInfoRow("Thời gian:",
              DateFormat('HH:mm - dd/MM/yyyy').format(trans.timestamp)),
          const SizedBox(height: 8),
          _buildInfoRow(
            "Giao dịch:",
            isImport
                ? "Nhập kho (+${trans.quantity})"
                : "Xuất kho (-${trans.quantity})",
            valueColor: isImport ? Colors.green : Colors.redAccent,
            isBold: true,
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            "Tồn kho sau GD:",
            "${trans.stockAfter} sản phẩm",
            valueColor: isEZOrder ? primaryColor : Colors.blueGrey,
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            "Giá trị giao dịch:",
            "${currencyFormat.format(trans.totalValue)} VNĐ",
            isBold: true,
            valueColor: primaryColor,
          ),
          if (trans.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildInfoRow("Ghi chú:", trans.note),
          ]
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value,
      {bool isBold = false, Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(color: Colors.black87, fontSize: 14))),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.black,
              fontSize: 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }
}
