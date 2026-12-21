import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'state/app_controller.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

class ModbusPollApp extends ConsumerWidget {
  const ModbusPollApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final darkMode = ref.watch(appControllerProvider.select((s) => s.darkMode));
    return MaterialApp(
      title: 'Radzio! Modbus Master Simulator',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      home: const HomeScreen(),
    );
  }
}
