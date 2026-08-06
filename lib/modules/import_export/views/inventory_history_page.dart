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
  TimeFilter _currentFilter = TimeFilter.today;
  DateTimeRange? _selectedDateRange;
  final Color primaryColor = const Color(0xFF2211C2);
  final currencyFormat = NumberFormat('#,###', 'vi_VN');

  late final Stream<List<InventoryTransaction>> _transactionStream;
  final TransactionController _controller = TransactionController();

  @override
  void initState() {
    super.initState();
    _transactionStream = _controller.transactionHistory;
  }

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

  // Hàm chọn khoảng ngày tùy chỉnh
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
              stream: _transactionStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("Chưa có lịch sử giao dịch nào."));
                }

                // 1. Lọc danh sách theo thời gian
                final range = _getEffectiveRange();
                final List<InventoryTransaction> allData = snapshot.data!;
                List<InventoryTransaction> filteredTransactions =
                    allData.where((trans) {
                  final date = trans.timestamp;
                  return date.isAfter(
                          range.start.subtract(const Duration(seconds: 1))) &&
                      date.isBefore(range.end.add(const Duration(seconds: 1)));
                }).toList();

                // Đảm bảo dữ liệu được sắp xếp mới nhất lên đầu
                filteredTransactions
                    .sort((a, b) => b.timestamp.compareTo(a.timestamp));

                // Tính tổng tiền Nhập/Xuất
                double totalIn = filteredTransactions
                    .where((t) => t.type == 'import')
                    .fold(0, (sum, item) => sum + item.totalValue);
                double totalOut = filteredTransactions
                    .where((t) => t.type == 'export')
                    .fold(0, (sum, item) => sum + item.totalValue);

                // 2. THUẬT TOÁN GOM NHÓM (GROUPING)
                List<List<InventoryTransaction>> groupedTransactions = [];
                for (var trans in filteredTransactions) {
                  if (groupedTransactions.isEmpty) {
                    groupedTransactions.add([trans]);
                  } else {
                    var lastGroup = groupedTransactions.last;
                    var referenceTrans = lastGroup.first;

                    // Điều kiện gom nhóm: Cùng loại, Cùng ghi chú, Cách nhau < 2 phút
                    if (trans.type == referenceTrans.type &&
                        trans.note == referenceTrans.note &&
                        referenceTrans.timestamp
                                .difference(trans.timestamp)
                                .inSeconds
                                .abs() <
                            120) {
                      lastGroup.add(trans);
                    } else {
                      groupedTransactions.add([trans]);
                    }
                  }
                }

                return Column(
                  children: [
                    // Thẻ tổng kết giá trị Nhập/Xuất
                    _buildSummaryCard(totalIn, totalOut),

                    Expanded(
                      child: groupedTransactions.isEmpty
                          ? const Center(
                              child: Text(
                                  "Không có giao dịch trong thời gian này."))
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                              itemCount: groupedTransactions.length,
                              itemBuilder: (context, index) {
                                final group = groupedTransactions[index];
                                return _buildGroupedHistoryCard(group);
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

  // --- CÁC WIDGET PHỤ TRỢ ---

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
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text("${currencyFormat.format(value)}đ",
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }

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

  // --- CẬP NHẬT: GIAO DIỆN HIỂN THỊ PHIẾU GOM NHÓM ---
  Widget _buildGroupedHistoryCard(List<InventoryTransaction> group) {
    bool isImport = group.first.type == 'import';
    DateTime timestamp = group.first.timestamp;
    String note = group.first.note;

    // Tính tổng cho cả phiếu
    double totalGroupValue =
        group.fold(0, (sum, item) => sum + item.totalValue);
    int totalItems = group.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: isImport ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isImport ? Colors.green.shade200 : Colors.orange.shade200,
            width: 1),
      ),
      child: Theme(
        // Xóa đường gạch dưới mặc định của ExpansionTile
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          // [QUAN TRỌNG] Gắn Key để ExpansionTile nhớ trạng thái khi cuộn hoặc khi dữ liệu mới tải về
          key: PageStorageKey(group.first.id),

          // [QUAN TRỌNG] Đổi thành false để mặc định là ĐÓNG (Thu gọn)
          initiallyExpanded: false,

          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isImport ? Colors.green : Colors.orange,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                    isImport ? Icons.arrow_downward : Icons.arrow_upward,
                    color: Colors.white,
                    size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isImport ? "Phiếu Nhập Kho" : "Phiếu Xuất Kho",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isImport
                              ? Colors.green.shade800
                              : Colors.orange.shade800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('HH:mm - dd/MM/yyyy').format(timestamp),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),
                  const SizedBox(height: 10),

                  // Danh sách các mặt hàng trong phiếu
                  ...group
                      .map((item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(isImport ? "+" : "-",
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isImport
                                            ? Colors.green
                                            : Colors.red)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.productName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14)),
                                      Text(
                                          "SL: ${item.quantity}  |  Tồn kho mới: ${item.stockAfter}",
                                          style: const TextStyle(
                                              color: Colors.grey,
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Text(
                                  "${currencyFormat.format(item.totalValue)} đ",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                              ],
                            ),
                          ))
                      .toList(),

                  const SizedBox(height: 10),
                  const Divider(),

                  // Tổng giá trị và ghi chú
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Ghi chú: ",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Colors.grey)),
                        Expanded(
                            child: Text(note,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontStyle: FontStyle.italic))),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Tổng cộng ($totalItems món):",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        "${currencyFormat.format(totalGroupValue)} VNĐ",
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: primaryColor),
                      ),
                    ],
                  ),
                  // const SizedBox(height: 15),
                  // SizedBox(
                  //   width: double.infinity,
                  //   child: OutlinedButton.icon(
                  //     onPressed: () => Get.to(
                  //         () => TransactionDetailPage(invoiceGroup: group)),
                  //     icon: Icon(Icons.receipt_long,
                  //         color: primaryColor, size: 18),
                  //     label: Text("Xem chi tiết hóa đơn",
                  //         style: TextStyle(
                  //             color: primaryColor,
                  //             fontWeight: FontWeight.bold)),
                  //     style: OutlinedButton.styleFrom(
                  //       padding: const EdgeInsets.symmetric(vertical: 12),
                  //       side: BorderSide(color: primaryColor.withOpacity(0.5)),
                  //       shape: RoundedRectangleBorder(
                  //           borderRadius: BorderRadius.circular(10)),
                  //     ),
                  //   ),
                  // ),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Get.to(
                          () => TransactionDetailPage(invoiceGroup: group)),
                      icon: Icon(Icons.receipt_long,
                          color: primaryColor, size: 18),
                      label: Text("Xem chi tiết hóa đơn",
                          style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: primaryColor.withOpacity(0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
