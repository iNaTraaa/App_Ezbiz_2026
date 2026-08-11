import 'dart:convert';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/analysis/views/revenue_page.dart';
import 'package:ezbiz/modules/analysis/services/analysis_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/analysis/models/product_compare_price_model.dart';
import 'package:ezbiz/modules/analysis/views/all_price_recommendations_page.dart';
import 'package:ezbiz/modules/analysis/widgets/product_compare_card.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';

class OverviewAnalyticsPage extends StatefulWidget {
  final List<OrderModel> orders;
  final String filter;
  final bool? isLoading;

  const OverviewAnalyticsPage({
    super.key,
    required this.orders,
    required this.filter,
    this.isLoading,
  });

  @override
  State<OverviewAnalyticsPage> createState() => _OverviewAnalyticsPageState();
}

class _OverviewAnalyticsPageState extends State<OverviewAnalyticsPage> {
  bool _isMarketComparisonExpanded = false;
  bool _isPriceComparisonExpanded = false;
  String? _ezbizAdvice;
  bool _isLoadingAdvice = false;

  Map<String, dynamic>? _shopPerformanceData;
  bool _isLoadingPerformance = true;

  @override
  void initState() {
    super.initState();
    _loadPerformanceData();
    _fetchEzbizAdvice();
  }

  Future<void> _loadPerformanceData() async {
    // Đọc dữ liệu từ cache trước
    final cachedData = await AnalysisService.getShopPerformanceCache();
    if (cachedData != null && mounted) {
      setState(() {
        _shopPerformanceData = cachedData;
        _isLoadingPerformance = false;
      });
    }

    // Tải dữ liệu mới từ API
    final serverData = await AnalysisService.getShopPerformance();
    if (serverData != null) {
      final bool isDifferent = cachedData == null || jsonEncode(cachedData) != jsonEncode(serverData);
      
      if (isDifferent) {
        // Lưu dữ liệu mới vào cache
        await AnalysisService.saveShopPerformanceCache(serverData);
        if (mounted) {
          setState(() {
            _shopPerformanceData = serverData;
            _isLoadingPerformance = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoadingPerformance = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoadingPerformance = false;
        });
      }
    }
  }

  Future<void> _fetchEzbizAdvice() async {
    setState(() {
      _isLoadingAdvice = true;
    });
    try {
      final int targetMonth = DateTime.now().month;
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/predict-cpi"),
        headers: AppConfig.headers,
        body: jsonEncode({
          "cpi_history": [108.56, 109.51, 110.43],
          "target_month": targetMonth,
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['advice'] != null) {
          if (mounted) {
            setState(() {
              _ezbizAdvice = data['advice'] as String;
            });
          }
        }
      } else {
        debugPrint("Failed to fetch EZBIZ advice: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Error fetching EZBIZ advice: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAdvice = false;
        });
      }
    }
  }

  List<TextSpan> _buildColoredAdviceSpans(String text) {
    final List<TextSpan> spans = [];
    final RegExp regExp = RegExp(r'(ổn định|giảm|tăng cao|tăng)', caseSensitive: false);
    int lastMatchEnd = 0;
    bool hasMatchedAlready = false;
    
    final matches = regExp.allMatches(text);
    for (final match in matches) {
      if (hasMatchedAlready) {
        break;
      }
      if (match.start > lastMatchEnd) {
        spans.add(TextSpan(
          text: text.substring(lastMatchEnd, match.start),
        ));
      }
      
      final matchedText = match.group(0)!;
      Color keywordColor;
      if (matchedText.toLowerCase().contains('giảm')) {
        keywordColor = Colors.orange.shade800;
      } else if (matchedText.toLowerCase().contains('ổn định')) {
        keywordColor = Colors.blue.shade700;
      } else {
        keywordColor = Colors.green.shade700;
      }
      
      spans.add(TextSpan(
        text: matchedText,
        style: TextStyle(
          color: keywordColor,
          fontWeight: FontWeight.bold,
        ),
      ));
      
      lastMatchEnd = match.end;
      hasMatchedAlready = true;
    }
    
    if (lastMatchEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastMatchEnd),
      ));
    }
    
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final String? uid = Get.find<AuthController>().currentUser.value?.id;

    if (uid == null) {
      final metrics = _calculateMetrics();
      return _buildContent(context, metrics, null, currencyFormat, isLoading: false);
    }

    final localMetrics = _calculateMetrics();

    // Xác định xem có cần hiển thị hiệu ứng shimmer loading không
    final bool showLoading = widget.isLoading ?? (_shopPerformanceData == null && _isLoadingPerformance);

    // Nếu chưa có dữ liệu và đang tải -> Hiển thị Shimmer
    if (_shopPerformanceData == null && showLoading) {
      return _buildContent(context, localMetrics, null, currencyFormat, isLoading: true);
    }

    // Nếu không có dữ liệu (kể cả sau khi tải xong hoặc lỗi) -> Dùng localMetrics
    if (_shopPerformanceData == null) {
      return _buildContent(context, localMetrics, null, currencyFormat, isLoading: false);
    }

    // Đã có dữ liệu từ cache hoặc server
    final metrics = _mapDashboardDataToMetrics(_shopPerformanceData!);
    return _buildContent(context, metrics, _shopPerformanceData, currencyFormat, isLoading: showLoading);
  }

  Widget _buildContent(
    BuildContext context,
    Map<String, dynamic> metrics,
    Map<String, dynamic>? rawData,
    NumberFormat currencyFormat, {
    bool isLoading = false,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHealthCard(metrics, isLoading: isLoading),
          const SizedBox(height: 20),
          _buildKPISection(metrics, currencyFormat, isLoading: isLoading),
          const SizedBox(height: 24),
          _buildComparisonSection(metrics, currencyFormat, rawData, isLoading: isLoading),
          const SizedBox(height: 24),
          _buildMarketComparison(metrics, currencyFormat, rawData),
          const SizedBox(height: 24),
          _buildProductPriceComparisonSection(currencyFormat),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Map<String, dynamic> _mapDashboardDataToMetrics(Map<String, dynamic> data) {
    final String filter = widget.filter;
    double currentRevenue = 0.0;
    int currentOrderCount = 0;
    double growthRate = 0.0;
    double growthVolume = 0.0;

    if (filter == "Hôm nay") {
      currentRevenue = (data['doanh_thu_hom_nay'] as num?)?.toDouble() ?? 0.0;
      currentOrderCount = (data['san_luong_hom_nay'] as num?)?.toInt() ?? 0;
      growthRate =
          (data['growth_revenue_1d_percent'] as num?)?.toDouble() ?? 0.0;
      growthVolume =
          (data['growth_volume_1d_percent'] as num?)?.toDouble() ?? 0.0;
    } else if (filter == "7 ngày") {
      currentRevenue = (data['doanh_thu_tuan_nay'] as num?)?.toDouble() ?? 0.0;
      currentOrderCount = (data['san_luong_tuan_nay'] as num?)?.toInt() ?? 0;
      growthRate =
          (data['growth_revenue_7d_percent'] as num?)?.toDouble() ?? 0.0;
      growthVolume =
          (data['growth_volume_7d_percent'] as num?)?.toDouble() ?? 0.0;
    } else if (filter == "30 ngày") {
      currentRevenue = (data['doanh_thu_thang_nay'] as num?)?.toDouble() ?? 0.0;
      currentOrderCount = (data['san_luong_thang_nay'] as num?)?.toInt() ?? 0;
      growthRate =
          (data['growth_revenue_30d_percent'] as num?)?.toDouble() ?? 0.0;
      growthVolume =
          (data['growth_volume_30d_percent'] as num?)?.toDouble() ?? 0.0;
    } else if (filter == "Năm nay") {
      currentRevenue = (data['doanh_thu_nam_nay'] as num?)?.toDouble() ?? 0.0;
      currentOrderCount = (data['san_luong_nam_nay'] as num?)?.toInt() ?? 0;
      growthRate =
          (data['growth_revenue_365d_percent'] as num?)?.toDouble() ?? 0.0;
      growthVolume =
          (data['growth_volume_365d_percent'] as num?)?.toDouble() ?? 0.0;
    }

    // Use actual local calculations for prevRevenue and lastYearRevenue from order history
    final localMetrics = _calculateMetrics();
    double prevRevenue = localMetrics['prevRevenue'] ?? 0.0;
    double lastYearRevenue = localMetrics['lastYearRevenue'] ?? 0.0;

    return {
      'currentRevenue': currentRevenue,
      'prevRevenue': prevRevenue,
      'lastYearRevenue': lastYearRevenue,
      'currentOrderCount': currentOrderCount,
      'growthRate': growthRate,
      'growthVolume': growthVolume,
      'isFromFirestore': true,
    };
  }

  Widget _buildHealthCard(Map<String, dynamic> metrics, {bool isLoading = false}) {
    final double growth = metrics['growthRate'] ?? 0.0;
    String status = "Ổn định";
    Color color = Colors.blue;
    IconData icon = Icons.trending_flat;

    if (growth > 10) {
      status = "Tăng trưởng mạnh";
      color = Colors.green;
      icon = Icons.trending_up;
    } else if (growth > 0) {
      status = "Đang phát triển";
      color = Colors.lightGreen;
      icon = Icons.trending_up;
    } else if (growth < 0) {
      status = "Cần chú ý";
      color = Colors.orange;
      icon = Icons.trending_down;
    }

    return GestureDetector(
      onTap: () {
        DefaultTabController.of(context).animateTo(2);
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isLoading
                ? [Colors.grey.shade300, Colors.grey.shade400]
                : [color.withOpacity(0.8), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: isLoading ? Colors.grey.withOpacity(0.2) : color.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(isLoading ? Icons.hourglass_empty : icon, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Tình trạng kinh doanh",
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  isLoading
                      ? const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: ShimmerPlaceholder(width: 120, height: 20, borderRadius: 4),
                        )
                      : Text(
                          status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ],
              ),
            ),
            if (isLoading)
              const ShimmerPlaceholder(width: 50, height: 20, borderRadius: 4)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(1)}%",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    "so với trước",
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildKPISection(Map<String, dynamic> metrics, NumberFormat format, {bool isLoading = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Chỉ số chính",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildKPICard(
                "Doanh thu",
                format.format(metrics['currentRevenue'] ?? 0.0),
                Icons.payments_outlined,
                const Color(0xFF2211C2),
                isLoading: isLoading,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKPICard(
                "Sản lượng đã bán",
                "${metrics['currentOrderCount'] ?? 0}",
                Icons.shopping_bag_outlined,
                const Color(0xFFFF8C00),
                isLoading: isLoading,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKPICard(String title, String value, IconData icon, Color color, {bool isLoading = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 4),
          isLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: ShimmerPlaceholder(width: 80, height: 16),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildComparisonSection(Map<String, dynamic> metrics,
      NumberFormat format, Map<String, dynamic>? rawData, {bool isLoading = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "So sánh doanh thu",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            children: [
              _buildComparisonRow(
                "Kỳ trước",
                (metrics['prevRevenue'] as num?)?.toDouble() ?? 0.0,
                (metrics['currentRevenue'] as num?)?.toDouble() ?? 0.0,
                format,
                isLoading: isLoading,
              ),
              const Divider(height: 32),
              _buildComparisonRow(
                "Cùng kỳ năm trước",
                (metrics['lastYearRevenue'] as num?)?.toDouble() ?? 0.0,
                (metrics['currentRevenue'] as num?)?.toDouble() ?? 0.0,
                format,
                isLoading: isLoading,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonRow(
      String label, double prev, double current, NumberFormat format,
      {double? percentOverride, bool isLoading = false}) {
    final double diff = current - prev;
    final double percent = percentOverride ??
        (prev == 0 ? (current > 0 ? 100.0 : 0.0) : (diff / prev) * 100);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 14)),
            isLoading
                ? const ShimmerPlaceholder(width: 40, height: 14)
                : Text(
                    "${percent >= 0 ? '+' : ''}${percent.toStringAsFixed(1)}%",
                    style: TextStyle(
                      color: percent >= 0 ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  isLoading
                      ? const ShimmerPlaceholder(width: 60, height: 12)
                      : Text(format.format(prev),
                          style: const TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: isLoading ? null : 1.0,
                      backgroundColor: Colors.grey.shade200,
                      color: Colors.grey.shade400,
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  isLoading
                      ? const ShimmerPlaceholder(width: 80, height: 12)
                      : Text(format.format(current),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2211C2))),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: isLoading
                          ? null
                          : (current >= prev
                              ? 1.0
                              : (prev == 0 ? 0.0 : current / prev)),
                      backgroundColor: Colors.grey.shade200,
                      color: const Color(0xFF2211C2),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMarketComparison(Map<String, dynamic> metrics,
      NumberFormat format, Map<String, dynamic>? rawData) {
    final double marketPercent = (rawData != null)
        ? ((rawData['store_price_vs_market_percent'] as num?)?.toDouble() ??
            3.6)
        : 3.6;

    String statusText = "";
    String growthText = "";
    Color textColor = Colors.blue;

    if (marketPercent < 0) {
      statusText =
          "Tình hình kinh doanh của cửa hàng bạn đang ghi nhận mức tăng trưởng chậm. Hiện tại, hiệu quả kinh doanh của cửa hàng trong 7 ngày qua đang ";
      growthText = "thấp hơn ${marketPercent.abs().toStringAsFixed(1)}%";
      textColor = Colors.orange.shade800;
    } else if (marketPercent == 0) {
      statusText =
          "Tình hình kinh doanh của cửa hàng bạn đang ghi nhận mức ổn định. Hiện tại, hiệu quả kinh doanh của cửa hàng trong 7 ngày qua đang ";
      growthText = "tương đương";
      textColor = Colors.blue;
    } else {
      statusText =
          "Tình hình kinh doanh của cửa hàng bạn đang ghi nhận mức tăng trưởng tốt. Hiện tại, hiệu quả kinh doanh của cửa hàng trong 7 ngày qua đang ";
      growthText = "cao hơn ${marketPercent.toStringAsFixed(1)}%";
      textColor = Colors.green;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              _isMarketComparisonExpanded = !_isMarketComparisonExpanded;
            });
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Phân tích thị trường",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Icon(
                  _isMarketComparisonExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey.shade600,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: _isMarketComparisonExpanded
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.blue.shade50, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2211C2).withOpacity(0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.insights_rounded,
                              color: Colors.green,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Tốc độ tăng trưởng",
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  "Đánh giá hiệu suất kinh doanh thời gian qua",
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      RichText(
                        text: TextSpan(
                          style: const TextStyle(
                              fontSize: 14, color: Colors.black87, height: 1.6),
                          children: [
                            TextSpan(text: statusText),
                            TextSpan(
                              text: growthText,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const TextSpan(
                                text:
                                    " so với bình quân thị trường ngoài kia."),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFFF1F4F8), thickness: 1.5),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lightbulb_outline_rounded,
                            color: Colors.orange,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                  height: 1.5,
                                  fontFamily: 'Roboto',
                                ),
                                children: [
                                  const TextSpan(
                                    text: "Lời khuyên từ EZBIZ: ",
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const TextSpan(
                                    text: "Chúng tôi dự đoán rằng tháng sau ",
                                  ),
                                  if (_isLoadingAdvice)
                                    const TextSpan(
                                      text: "đang tải phân tích...",
                                      style: TextStyle(fontStyle: FontStyle.italic),
                                    )
                                  else if (_ezbizAdvice == null)
                                    const TextSpan(
                                      text: "chưa có dữ liệu dự báo thị trường lúc này.",
                                      style: TextStyle(fontStyle: FontStyle.italic),
                                    )
                                  else
                                    ..._buildColoredAdviceSpans(_ezbizAdvice!),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Map<String, dynamic> _calculateMetrics() {
    final DateTime now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);

    List<OrderModel> currentOrders = [];
    List<OrderModel> prevOrders = [];
    List<OrderModel> lastYearOrders = [];

    if (widget.filter == "Hôm nay") {
      currentOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(todayStart) ||
              o.createdAt.isAtSameMomentAs(todayStart))
          .toList();
      final DateTime yesterdayStart =
          todayStart.subtract(const Duration(days: 1));
      prevOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(yesterdayStart) &&
              o.createdAt.isBefore(todayStart))
          .toList();
    } else if (widget.filter == "7 ngày") {
      final DateTime start = todayStart.subtract(const Duration(days: 6));
      currentOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(start) || o.createdAt.isAtSameMomentAs(start))
          .toList();
      final DateTime prevStart = start.subtract(const Duration(days: 7));
      prevOrders = widget.orders
          .where((o) =>
              (o.createdAt.isAfter(prevStart) ||
                  o.createdAt.isAtSameMomentAs(prevStart)) &&
              o.createdAt.isBefore(start))
          .toList();
    } else if (widget.filter == "30 ngày") {
      final DateTime start = todayStart.subtract(const Duration(days: 29));
      currentOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(start) || o.createdAt.isAtSameMomentAs(start))
          .toList();
      final DateTime prevStart = start.subtract(const Duration(days: 30));
      prevOrders = widget.orders
          .where((o) =>
              (o.createdAt.isAfter(prevStart) ||
                  o.createdAt.isAtSameMomentAs(prevStart)) &&
              o.createdAt.isBefore(start))
          .toList();
    } else if (widget.filter == "Năm nay") {
      final DateTime yearStart = DateTime(now.year, 1, 1);
      currentOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(yearStart) ||
              o.createdAt.isAtSameMomentAs(yearStart))
          .toList();
      final DateTime lastYearStart = DateTime(now.year - 1, 1, 1);
      prevOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(lastYearStart) &&
              o.createdAt.isBefore(yearStart))
          .toList();
      lastYearOrders = prevOrders;
    }

    if (widget.filter != "Năm nay") {
      final DateTime lastYearCurrentStart =
          DateTime(now.year - 1, now.month, now.day);
      DateTime lastYearPeriodStart;
      if (widget.filter == "Hôm nay") {
        lastYearPeriodStart = lastYearCurrentStart;
      } else if (widget.filter == "7 ngày") {
        lastYearPeriodStart =
            lastYearCurrentStart.subtract(const Duration(days: 7));
      } else {
        lastYearPeriodStart =
            lastYearCurrentStart.subtract(const Duration(days: 30));
      }
      lastYearOrders = widget.orders
          .where((o) =>
              o.createdAt.isAfter(lastYearPeriodStart) &&
              o.createdAt
                  .isBefore(lastYearCurrentStart.add(const Duration(days: 1))))
          .toList();
    }

    final double currentRevenue = currentOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);
    final double prevRevenue = prevOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);
    final double lastYearRevenue = lastYearOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);

    final double growthRate = prevRevenue == 0
        ? (currentRevenue > 0 ? 100.0 : 0.0)
        : ((currentRevenue - prevRevenue) / prevRevenue) * 100;

    return {
      'currentRevenue': currentRevenue,
      'prevRevenue': prevRevenue,
      'lastYearRevenue': lastYearRevenue,
      'currentOrderCount': currentOrders.length,
      'growthRate': growthRate,
    };
  }

  Widget _buildProductPriceComparisonSection(NumberFormat format) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              _isPriceComparisonExpanded = !_isPriceComparisonExpanded;
            });
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Khuyến nghị tối ưu giá bán",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Icon(
                  _isPriceComparisonExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey.shade600,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: _isPriceComparisonExpanded
              ? FutureBuilder<List<ProductComparePriceModel>>(
                  future: AnalysisService.getComparePrices(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    if (snapshot.hasError || !snapshot.hasData) {
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade100),
                        ),
                        child: Center(
                          child: Text(
                            "Không thể tải dữ liệu so sánh giá",
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ),
                      );
                    }

                    final List<ProductComparePriceModel> validProducts = snapshot.data!
                        .where((p) => p.action.toUpperCase() != 'SET_NEW')
                        .toList();

                    if (validProducts.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade100),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.check_circle_outline_rounded,
                                  size: 40, color: Colors.green.shade400),
                              const SizedBox(height: 8),
                              Text(
                                "Tất cả giá bán hiện tại đều đang tối ưu!",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Không có đề xuất thay đổi giá.",
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    // Shuffle and show exactly 5 products
                    final List<ProductComparePriceModel> shuffledList =
                        List.from(validProducts)..shuffle();
                    final displayedProducts = shuffledList.take(5).toList();

                    return Column(
                      children: [
                        ...displayedProducts.map((product) {
                          return ProductCompareCard(
                              product: product, format: format);
                        }).toList(),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => Get.to(
                                () => const AllPriceRecommendationsPage()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF2211C2),
                              side: const BorderSide(
                                  color: Color(0xFF2211C2), width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "Xem tất cả khuyến nghị",
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                                SizedBox(width: 6),
                                Icon(Icons.arrow_forward_ios_rounded, size: 12),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class ShimmerPlaceholder extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}
