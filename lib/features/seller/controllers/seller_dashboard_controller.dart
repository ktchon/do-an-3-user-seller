import 'package:get/get.dart';
import 'package:shop_app/features/seller/repositories/seller_dashboard_repository.dart';

class SellerDashboardController extends GetxController {
  SellerDashboardController({SellerDashboardRepository? repository})
    : _repository = repository ?? SellerDashboardRepository();

  final SellerDashboardRepository _repository;

  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final dashboard = Rxn<SellerDashboardData>();

  final selectedRangeDays = 30.obs;
  final selectedGrouping = 'day'.obs;

  @override
  void onInit() {
    super.onInit();
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';

    try {
      dashboard.value = await _repository.loadDashboard(
        rangeDays: selectedRangeDays.value,
        grouping: selectedGrouping.value,
      );
    } catch (error) {
      errorMessage.value = error
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('StateError: ', '')
          .replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> changeRange(int days) async {
    if (![7, 30, 90].contains(days) || selectedRangeDays.value == days) {
      return;
    }

    selectedRangeDays.value = days;
    await loadDashboard();
  }

  Future<void> changeGrouping(String grouping) async {
    if (!['day', 'week', 'month'].contains(grouping) || selectedGrouping.value == grouping) {
      return;
    }

    selectedGrouping.value = grouping;
    await loadDashboard();
  }

  Future<void> refreshDashboard() => loadDashboard();
}
