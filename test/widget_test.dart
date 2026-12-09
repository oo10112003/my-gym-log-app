import 'package:flutter_test/flutter_test.dart';
import 'package:my_gym_log/main.dart';
import 'package:my_gym_log/providers/gym_provider.dart';
import 'package:my_gym_log/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('MyGymLog 啟動後正確顯示 4 大分頁導覽列', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final gymProvider = GymProvider(storage);

    await tester.pumpWidget(MyGymLogApp(gymProvider: gymProvider));
    await tester.pumpAndSettle();

    expect(find.text('今日訓練'), findsWidgets);
    expect(find.text('課表動作'), findsOneWidget);
    expect(find.text('紀錄工具'), findsOneWidget);
    expect(find.text('身體設定'), findsOneWidget);
  });
}
