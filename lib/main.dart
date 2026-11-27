import 'package:flutter/material.dart';

import 'controllers/timer_controller.dart';
import 'screens/home_screen.dart';
import 'services/timer_storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await TimerStorageService.create();
  final controller = TimerController(storage: storage);
  await controller.initialize();
  runApp(TimmerApp(controller: controller));
}

class TimmerApp extends StatelessWidget {
  const TimmerApp({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return MaterialApp(
          title: '运动打卡计时',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: controller.themeMode,
          home: HomeScreen(controller: controller),
        );
      },
    );
  }
}
