import 'package:book_store/app.dart';
import 'package:book_store/core/bindings/app_binding.dart';
import 'package:book_store/core/config/app_config.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppConfig.validate();

  AppBinding.preInit();
  await Get.find<SettingsRepository>().ready;
  await AppBinding.initAudio();

  runApp(const App());
}
