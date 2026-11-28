import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/routes/app_pages.dart';
import 'package:siawi_app/app/widgets/splash.dart';
// import 'package:siawi_app/app/widgets/version_checker.dart';
// import 'package:flutter_downloader/flutter_downloader.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:siawi_app/app/modules/home/views/MyHomePage.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('FCM Background Message: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(statusBarColor: Colors.transparent));

  SharedPreferences preferences = await SharedPreferences.getInstance();
  if (!preferences.containsKey('app_first_install_ms')) {
    await preferences.setInt(
      'app_first_install_ms',
      DateTime.now().millisecondsSinceEpoch,
    );
  }
  bool isLoggedIn = preferences.getInt('value') == 1;
  String savedRole = preferences.getString('role') ?? 'siswa';
  MyHomePage.activeRole = savedRole;

  runApp(MyApp(isLoggedIn: isLoggedIn, savedRole: savedRole));
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final String savedRole;
  const MyApp({super.key, this.isLoggedIn = false, this.savedRole = 'siswa'});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: "SIAWI",
      getPages: AppPages.routes,
      home: SplashScreen(
        onFinished: () {
          Get.offAllNamed(isLoggedIn ? Routes.HOME : Routes.LOGIN);
        },
      ),
    );
  }
}
