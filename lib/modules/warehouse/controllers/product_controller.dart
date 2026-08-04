import 'dart:async';
import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/services/product_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class ProductController extends GetxController {
  // Đối tượng kiểm soát trạng thái đăng nhập
  final AuthController _authController = Get.find<AuthController>();

  // Bộ lưu trữ dữ liệu tĩnh (static) dùng chung cho tất cả các đối tượng khởi tạo động
  static final RxList<Product> _productList = <Product>[].obs;
  static final RxBool _isLoading = true.obs;

  static bool _isCurrentlyFetching = false;

  ProductController() {
    // Nếu danh sách sản phẩm trống và chưa có tiến trình tải nào thì thực hiện tải dữ liệu
    if (_productList.isEmpty && !_isCurrentlyFetching) {
      fetchProducts();
    }
  }

  @override
  void onInit() {
    super.onInit();

    // Tự động tải lại danh sách sản phẩm khi người dùng thay đổi trạng thái đăng nhập
    ever(_authController.currentUser, (user) {
      if (user != null) {
        fetchProducts();
      } else {
        _productList.clear();
        _isLoading.value = true;
      }
    });

    // Nếu đã đăng nhập sẵn trước đó thì thực hiện tải luôn dữ liệu
    if (_authController.currentUser.value != null) {
      fetchProducts();
    }
  }

  // Tương thích ngược với các views truy vấn biến thường
  RxList<Product> get productList => _productList;
  RxBool get isLoading => _isLoading;

  // Tải danh sách sản phẩm
  Future<void> fetchProducts({String? category, String? provider}) async {
    if (_isCurrentlyFetching) return;

    try {
      _isCurrentlyFetching = true;
      _isLoading.value = true;
      _productList
          .clear(); // Xóa sạch danh sách cũ tránh hiển thị dữ liệu của acc trước
      final data = await ProductService.getProducts(
          category: category, provider: provider);
      _productList.assignAll(data);
    } catch (e) {
      print("Lỗi tải sản phẩm: $e");
    } finally {
      _isLoading.value = false;
      _isCurrentlyFetching = false;
    }
  }

  // Thêm sản phẩm mới vào kho
  Future<void> addProduct(Product product) async {
    try {
      final success = await ProductService.addProduct(product);
      if (success) {
        await fetchProducts();
      }
    } catch (e) {
      print("Lỗi khi thêm sản phẩm: $e");
    }
  }

  // Cập nhật thông tin sản phẩm
  Future<void> updateProduct(Product product) async {
    try {
      final success = await ProductService.updateProduct(product);
      if (success) {
        await fetchProducts();
      }
    } catch (e) {
      print("Lỗi khi cập nhật sản phẩm: $e");
      rethrow;
    }
  }

  // Xóa sản phẩm khỏi kho
  Future<bool> deleteProduct(String id) async {
    try {
      final success = await ProductService.deleteProduct(id);
      if (success) {
        await fetchProducts();
        return true;
      }
    } catch (e) {
      print("Lỗi khi xóa sản phẩm: $e");
    }
    return false;
  }

  // Nhập thêm số lượng vào sản phẩm đã có
  Future<void> restockProduct(String productId, int addedQuantity) async {
    try {
      final success =
          await ProductService.restockProduct(productId, addedQuantity);
      if (success) {
        await fetchProducts();
      }
    } catch (e) {
      print("Lỗi khi nhập kho: $e");
      rethrow;
    }
  }

  // Tìm sản phẩm theo mã SKU
  Future<Product?> getProductBySKU(String sku) async {
    print("SKU nhận từ Camera: '$sku'");
    try {
      return await ProductService.getProductBySKU(sku);
    } catch (e) {
      print("Lỗi truy vấn SKU: $e");
      return null;
    }
  }

  // Lấy chi tiết sản phẩm theo ID
  Future<Product?> getProductById(String id) async {
    try {
      return await ProductService.getProductById(id);
    } catch (e) {
      print("Lỗi lấy chi tiết sản phẩm theo ID: $e");
      return null;
    }
  }

  // Cập nhật giảm số lượng tồn kho sau khi bán hàng
  Future<void> decreaseStockAfterPayment(List<CartItem> cartItems) async {
    try {
      final success = await ProductService.decreaseStock(cartItems);
      if (success) {
        await fetchProducts();
      }
    } catch (e) {
      print("Lỗi hệ thống khi trừ kho: $e");
      rethrow;
    }
  }

  // Hoàn lại số lượng tồn kho khi hủy đơn hàng
  Future<void> increaseStockAfterCancellation(List<CartItem> cartItems) async {
    try {
      final success = await ProductService.increaseStock(cartItems);
      if (success) {
        await fetchProducts();
      }
    } catch (e) {
      print("Lỗi hệ thống khi hoàn kho: $e");
      rethrow;
    }
  }

  // Kiểm tra mã SKU xem có duy nhất không
  Future<bool> isSkuUnique(String sku, {String? excludeProductId}) async {
    try {
      return await ProductService.checkSkuUnique(sku,
          excludeId: excludeProductId);
    } catch (e) {
      print("Lỗi check trùng SKU: $e");
      return false;
    }
  }

  // Lấy tên sản phẩm theo id phục vụ hiển thị
  Future<String?> getProductNameById(String id) async {
    final p = _productList.firstWhereOrNull((item) => item.id == id);
    return p?.name;
  }

  // Tạo nhanh sản phẩm nếu không tìm thấy trong kho
  Future<Product> createQuickProduct({
    required String name,
    required String supplierName,
    required String sku,
    required double price,
  }) async {
    Product newProduct = Product(
      id: '',
      name: name,
      sku: sku.isNotEmpty ? sku : (name.length < 15 ? name.toUpperCase() : ""),
      category: 'Chưa phân loại',
      price: price,
      stock: 0,
      provider: supplierName,
      description: 'Tạo tự động từ AI/Excel',
    );
    final success = await ProductService.addProduct(newProduct);
    if (success) {
      await fetchProducts();
    }
    return newProduct;
  }

  // TRẢ VỀ LUỒNG SỰ KIỆN (STREAM) TƯƠNG THÍCH VỚI WIDGETS 
  // Trả về stream của toàn bộ sản phẩm
  Stream<List<Product>> get products async* {
    yield _productList.toList();
    yield* _productList.stream;
  }

  // Lọc sản phẩm theo nhà cung cấp dạng Stream
  Stream<List<Product>> getProductsBySupplier(String supplierName) async* {
    yield _productList.where((p) => p.provider == supplierName).toList();
    yield* _productList.stream.map((list) {
      return list.where((p) => p.provider == supplierName).toList();
    });
  }

  // Lọc sản phẩm theo danh mục dạng Stream
  Stream<List<Product>> getProductsByCategory(String categoryName) async* {
    yield _productList.where((p) => p.category == categoryName).toList();
    yield* _productList.stream.map((list) {
      return list.where((p) => p.category == categoryName).toList();
    });
  }

  // Lọc sản phẩm tổng hợp theo danh mục chọn
  Stream<List<Product>> getFilteredProducts(String category) async* {
    if (category == "Phân loại") {
      yield _productList.toList();
    } else {
      yield _productList.where((p) => p.category == category).toList();
    }
    yield* _productList.stream.map((list) {
      if (category == "Phân loại") {
        return list;
      }
      return list.where((p) => p.category == category).toList();
    });
  }

  // Lấy danh sách tên phân loại sản phẩm duy nhất dạng Stream
  Stream<List<String>> getCategoryNames() async* {
    final getNames = (List<Product> list) {
      final categories = list
          .map((doc) => doc.category)
          .where((cat) => cat.isNotEmpty)
          .toSet()
          .toList();
      categories.sort();
      return categories;
    };
    yield getNames(_productList);
    yield* _productList.stream.map(getNames);
  }

  // Ép buộc làm mới dữ liệu
  Future<void> forceRefresh() async {
    await fetchProducts();
  }
}
