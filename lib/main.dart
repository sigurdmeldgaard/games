import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'core/widgets/celebration_stage.dart';
import 'home/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  CelebrationShaders.preload();
  runApp(const PlayBoxApp());
}

class PlayBoxApp extends StatelessWidget {
  const PlayBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpilleKassen',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: const HomeScreen(),
    );
  }
}
