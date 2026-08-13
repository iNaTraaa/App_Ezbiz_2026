import 'package:get/get.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/supplier/services/supplier_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:intl/intl.dart';

class SupplierController extends GetxController {
  static final RxList<Supplier> _supplierList = <Supplier>[].obs;
  static final RxBool _isLoading = true.obs;

  // Cờ hiệu tĩnh ngăn chặn việc tải dữ liệu trùng lặp hoặc lặp vô hạn
  static bool _isCurrentlyFetching = false;

  final AuthController _authController = Get.find<AuthController>();

  SupplierController() {
    if (_supplierList.isEmpty && !_isCurrentlyFetching) {
      fetchSuppliers();
    }
  }

  @override
  void onInit() {
    super.onInit();

    // Tự động tải lại/xóa nhà cung cấp khi người dùng thay đổi trạng thái đăng nhập
    ever(_authController.currentUser, (user) {
      if (user != null) {
        fetchSuppliers();
      } else {
        _supplierList.clear();
        _isLoading.value = true;
      }
    });

    if (_authController.currentUser.value != null) {
      fetchSuppliers();
    }
  }

  // Tải danh sách nhà cung cấp từ FastAPI
  Future<void> fetchSuppliers() async {
    if (_isCurrentlyFetching) return;

    try {
      _isCurrentlyFetching = true;
      _isLoading.value = true;
      _supplierList.clear(); // Xóa sạch dữ liệu cũ tránh hiển thị dữ liệu của acc trước
      final data = await SupplierService.getSuppliers();
      _supplierList.assignAll(data);
    } catch (e) {
      print("Lỗi tải nhà cung cấp: $e");
    } finally {
      _isLoading.value = false;
      _isCurrentlyFetching = false;
    }
  }

  // Thêm nhà cung cấp mới
  Future<void> addSupplier(Supplier supplier) async {
    try {
      final success = await SupplierService.addSupplier(supplier);
      if (success) {
        await fetchSuppliers();
      }
    } catch (e) {
      print("Lỗi khi thêm nhà cung cấp: $e");
    }
  }

  // Cập nhật thông tin nhà cung cấp
  Future<void> updateSupplier(Supplier supplier) async {
    try {
      final success = await SupplierService.updateSupplier(supplier);
      if (success) {
        await fetchSuppliers();
      }
    } catch (e) {
      print("Lỗi khi cập nhật nhà cung cấp: $e");
    }
  }

  // Xóa nhà cung cấp
  Future<void> deleteSupplier(String id) async {
    try {
      final success = await SupplierService.deleteSupplier(id);
      if (success) {
        await fetchSuppliers();
      }
    } catch (e) {
      print("Lỗi khi xóa nhà cung cấp: $e");
    }
  }

  // Tìm và thêm nhà cung cấp mới dựa theo tên (phục vụ import Excel)
  Future<String> findOrCreateSupplier(String supplierName) async {
    final name = supplierName.trim();
    if (name.isEmpty) return "";

    try {
      final existing = _supplierList.firstWhereOrNull((s) => s.name.toLowerCase() == name.toLowerCase());
      if (existing != null) {
        return existing.id;
      }

      final newSupplier = Supplier(
        id: '',
        name: name,
        phone: '',
        email: '',
        address: '',
        description: 'Tự động tạo từ file Excel vào lúc ${DateFormat('HH:mm dd/MM/yyyy').format(DateTime.now())}',
        imageUrl: '',
        categories: [],
        debt: 0.0,
      );

      final success = await SupplierService.addSupplier(newSupplier);
      if (success) {
        await fetchSuppliers();
        final created = _supplierList.firstWhereOrNull((s) => s.name.toLowerCase() == name.toLowerCase());
        return created?.id ?? "";
      }
    } catch (e) {
      print("Lỗi khi tìm/tạo nhà cung cấp: $e");
    }
    return "";
  }

  // Trả về stream danh sách nhà cung cấp tương thích với StreamBuilder của UI cũ
  Stream<List<Supplier>> get suppliers async* {
    yield _supplierList.toList();
    yield* _supplierList.stream;
  }

  // Getter theo dõi trạng thái tải dữ liệu
  RxBool get isLoading => _isLoading;

  // Hỗ trợ làm mới dữ liệu thủ công từ bên ngoài
  Future<void> forceRefresh() async {
    await fetchSuppliers();
  }
}
