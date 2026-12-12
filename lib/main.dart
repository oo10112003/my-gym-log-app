import 'package:flutter/material.dart';

import 'providers/gym_provider.dart';
import 'screens/body_settings_screen.dart';
import 'screens/history_tools_screen.dart';
import 'screens/routines_exercises_screen.dart';
import 'screens/workout_screen.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  final storage = await StorageService.create();
  final gymProvider = GymProvider(storage);
  runApp(MyGymLogApp(gymProvider: gymProvider));
}

/// MyGymLog 應用程式主入口
/// 支援跟隨 iPhone 系統設定自動切換深色／淺色模式
class MyGymLogApp extends StatelessWidget {
  final GymProvider gymProvider;

  const MyGymLogApp({
    super.key,
    required this.gymProvider,
  });

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF2563EB);

    return MaterialApp(
      title: 'MyGymLog',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
      ),
      home: MainShellScreen(gymProvider: gymProvider),
    );
  }
}

/// 底部導覽列主框架（4 大分頁）
/// 使用 IndexedStack 保留各分頁狀態，避免切換分頁時中斷進行中的訓練
class MainShellScreen extends StatefulWidget {
  final GymProvider gymProvider;

  const MainShellScreen({
    super.key,
    required this.gymProvider,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.gymProvider,
      builder: (context, _) {
        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: [
              WorkoutScreen(gymProvider: widget.gymProvider),
              RoutinesExercisesScreen(gymProvider: widget.gymProvider),
              HistoryToolsScreen(gymProvider: widget.gymProvider),
              BodySettingsScreen(gymProvider: widget.gymProvider),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.fitness_center_outlined),
                selectedIcon: Icon(Icons.fitness_center),
                label: '今日訓練',
              ),
              NavigationDestination(
                icon: Icon(Icons.list_alt_outlined),
                selectedIcon: Icon(Icons.list_alt),
                label: '課表動作',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: '紀錄工具',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: '身體設定',
              ),
            ],
          ),
        );
      },
    );
  }
}
