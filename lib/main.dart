import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme.dart';
import 'data/app_store.dart';
import 'features/editor/widgets/eyedropper.dart';
import 'data/font_store.dart';
import 'features/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(await SharedPreferences.getInstance());
  await FontStore.loadAll();
  runApp(MaterialApp(
    title: 'EVROM 3D',
    debugShowCheckedModeBanner: false,
    theme: evromTheme(),
    builder: (context, child) =>
        RepaintBoundary(key: screenKey, child: child),
    home: HomeShell(store: store),
  ));
}
