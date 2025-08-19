import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class PointsController extends GetxController {
  static const String _pointsKey = 'fantasy_points_total_v1';
  final GetStorage _box = GetStorage();

  final RxInt totalPoints = 0.obs;

  @override
  void onInit() {
    super.onInit();
    totalPoints.value = _box.read(_pointsKey) ?? 0;
    ever<int>(totalPoints, (v) => _box.write(_pointsKey, v));
  }

  void award(int points) {
    totalPoints.value += points;
  }
}


