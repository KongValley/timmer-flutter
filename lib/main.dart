import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'controllers/timer_controller.dart';
import 'screens/home_screen.dart';
import 'widgets/motion_widgets.dart';
import 'services/timer_storage_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_snack_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Smooth pointer resampling onto 120Hz+ / 144Hz+ vsync boundaries.
  GestureBinding.instance.resamplingEnabled = true;
  final storage = await TimerStorageService.create();
  final controller = TimerController(storage: storage);
  await controller.initialize();
  runApp(TimmerApp(controller: controller));
}

class TimmerApp extends StatefulWidget {
  const TimmerApp({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  @override
  State<TimmerApp> createState() => _TimmerAppState();
}

class _TimmerAppState extends State<TimmerApp> {
  final AppSnackBarController _snackBarController = AppSnackBarController();

  @override
  void dispose() {
    _snackBarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSnackBarScope(
      controller: _snackBarController,
      child: SelectedListenableBuilder<ThemeMode>(
        listenable: widget.controller,
        selector: () => widget.controller.themeMode,
        builder: (context, themeMode, _) {
          return MaterialApp(
            scaffoldMessengerKey: _snackBarController.messengerKey,
            title: '运动打卡',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeMode,
            home: HomeScreen(controller: widget.controller),
          );
        },
      ),
    );
  }
}
