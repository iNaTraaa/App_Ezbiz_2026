import 'package:get/get.dart';
import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/modules/category/services/category_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class CategoryController extends GetxController {
  static final RxList<Category> _categoryList = <Category>[].obs;
  static final RxMap<String, int> _categoryCounts = <String, int>{}.obs;
  static final RxBool _isLoading = true.obs;

  // Ngăn gọi api vô tận hay trùng lặp 
  static bool _isCurrentlyFetching = false;

  final AuthController _authController = Get.find<AuthController>();

  CategoryController() {
    // Nếu danh mục trống và chưa có tiến trình tải nào thì thực hiện tải dữ liệu
    if (_categoryList.isEmpty && !_isCurrentlyFetching) {
      fetchCategories();
    }
  }

  @override
  void onInit() {
    super.onInit();

    // Tự động tải lại/xóa danh mục khi người dùng thay đổi trạng thái đăng nhập
    ever(_authController.currentUser, (user) {
      if (user != null) {
        fetchCategories();
      } else {
        _categoryList.clear();
        _categoryCounts.clear();
        _isLoading.value = true;
      }
    });

    if (_authController.currentUser.value != null) {
      fetchCategories();
    }
  }

  // Tải danh mục và thống kê số lượng
  Future<void> fetchCategories() async {
    if (_isCurrentlyFetching) return;

    try {
      _isCurrentlyFetching = true;
      _isLoading.value = true;
      _categoryList
          .clear(); // Xóa sạch dữ liệu cũ tránh hiển thị dữ liệu của acc trước
      _categoryCounts.clear();
      final list = await CategoryService.getCategories();
      _categoryList.assignAll(list);

      final counts = await CategoryService.getCategoryCounts();
      _categoryCounts.assignAll(counts);
    } catch (e) {
      print("Lỗi tải danh mục: $e");
    } finally {
      _isLoading.value = false;
      _isCurrentlyFetching = false;
    }
  }

  // Thêm danh mục mới
  Future<void> addCategory(String name) async {
    try {
      final success = await CategoryService.addCategory(name);
      if (success) {
        await fetchCategories();
      }
    } catch (e) {
      print("Lỗi khi thêm danh mục: $e");
    }
  }

  // Cập nhật thông tin danh mục
  Future<void> updateCategory(Category category) async {
    try {
      final success = await CategoryService.updateCategory(category);
      if (success) {
        await fetchCategories();
      }
    } catch (e) {
      print("Lỗi khi cập nhật danh mục: $e");
    }
  }

  // Xóa danh mục
  Future<void> deleteCategory(String id) async {
    try {
      final success = await CategoryService.deleteCategory(id);
      if (success) {
        await fetchCategories();
      }
    } catch (e) {
      print("Lỗi khi xóa danh mục: $e");
    }
  }

  // Trả về Stream danh sách danh mục tương thích với StreamBuilder của UI cũ
  Stream<List<Category>> get categories async* {
    yield _categoryList.toList();
    yield* _categoryList.stream;
  }

  // Trả về Stream bản đồ đếm sản phẩm trong mỗi danh mục
  Stream<Map<String, int>> get categoryCounts async* {
    yield Map<String, int>.from(_categoryCounts);
    yield* _categoryCounts.stream;
  }

  // Lấy danh sách tên các danh mục hiện tại
  Stream<List<String>> getExistingCategories() async* {
    yield _categoryList.map((c) => c.name).toList();
    yield* _categoryList.stream.map((list) => list.map((c) => c.name).toList());
  }

  // Theo dõi trạng thái tải dữ liệu
  RxBool get isLoading => _isLoading;

  // Cho phép ép buộc làm mới dữ liệu từ bên ngoài (pull-to-refresh)
  Future<void> forceRefresh() async {
    await fetchCategories();
  }
}
