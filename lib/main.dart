import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'home/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PlayBoxApp());
}

class PlayBoxApp extends StatelessWidget {
  const PlayBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PlayBox Arcade',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: const HomeScreen(),
    );
  }
}
