import 'dart:ui';



import 'package:app_links/app_links.dart';

import 'package:firebase_app_check/firebase_app_check.dart';

import 'package:firebase_core/firebase_core.dart';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:flutter_web_plugins/url_strategy.dart';

import 'package:shared_preferences/shared_preferences.dart';



import 'app_locale.dart';

import 'app_navigator.dart';

import 'constants/app_colors.dart';

import 'services/thai_amphoe_repository.dart';

import 'widgets/agrithai_brand.dart';

import 'firebase_options.dart';

import 'l10n/app_text.dart';

import 'screens/create_listing_screen.dart';

import 'screens/home_screen.dart';

import 'screens/listing_detail_screen.dart';

import 'screens/login_screen.dart';

import 'screens/my_market_screen.dart';

import 'screens/profile_screen.dart';

import 'screens/splash_screen.dart';

import 'services/deep_link_parser.dart';

import 'services/pending_deep_link.dart';

import 'services/app_deep_link_coordinator.dart';



Future<void> _captureListingDeepLinkAtLaunch() async {

  if (kIsWeb) {

    final String? id = DeepLinkParser.listingIdFromUri(Uri.base);

    if (id != null && id.isNotEmpty) {

      PendingDeepLink.setListingId(id);

    }

    return;

  }

  try {

    final Uri? initial = await AppLinks().getInitialLink();

    final String? id = DeepLinkParser.listingIdFromUri(initial);

    if (id != null && id.isNotEmpty) {

      PendingDeepLink.setListingId(id);

    }

  } catch (_) {}

}



Future<void> main() async {

  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {

    usePathUrlStrategy();

  }

  await ThaiAmphoeRepository.ensureLoaded();

  await _captureListingDeepLinkAtLaunch();

  String? firebaseSetupError;

  try {

    await Firebase.initializeApp(

      options: DefaultFirebaseOptions.currentPlatform,

    );

  } on UnsupportedError {

    try {

      await Firebase.initializeApp();

    } catch (e) {

      firebaseSetupError = e.toString();

    }

  } catch (e) {

    firebaseSetupError = e.toString();

  }



  if (firebaseSetupError == null && !kIsWeb) {

    await FirebaseCrashlytics.instance

        .setCrashlyticsCollectionEnabled(!kDebugMode);



    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;



    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {

      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);

      return true;

    };



    const bool forceAppCheckDebug = bool.fromEnvironment(

      'APP_CHECK_DEBUG',

      defaultValue: false,

    );

    final bool useDebugProvider = kDebugMode || forceAppCheckDebug;

    try {

      await FirebaseAppCheck.instance.activate(

        providerAndroid: useDebugProvider

            ? const AndroidDebugProvider()

            : const AndroidPlayIntegrityProvider(),

        providerApple: useDebugProvider

            ? const AppleDebugProvider()

            : const AppleDeviceCheckProvider(),

      );



      if (useDebugProvider) {

        try {

          final String? token = await FirebaseAppCheck.instance.getToken();

          debugPrint(

            '[AppCheck] OK provider=debug tokenLen=${token?.length ?? 0}',

          );

        } catch (e) {

          debugPrint('[AppCheck] token fetch FAILED: $e');

        }

      }

    } catch (e, s) {

      FirebaseCrashlytics.instance.recordError(

        e,

        s,

        reason: 'FirebaseAppCheck.activate failed',

      );

    }

  }



  // Web App Check: optional reCAPTCHA v3 site key via --dart-define=WEB_RECAPTCHA_SITE_KEY=...

  if (firebaseSetupError == null && kIsWeb) {

    const String webRecaptchaKey = String.fromEnvironment(

      'WEB_RECAPTCHA_SITE_KEY',

    );

    if (webRecaptchaKey.isNotEmpty) {

      try {

        await FirebaseAppCheck.instance.activate(

          providerWeb: ReCaptchaV3Provider(webRecaptchaKey),

        );

      } catch (e) {

        debugPrint('[AppCheck] web activate failed: $e');

      }

    }

  }



  runApp(AgriThaiApp(firebaseSetupError: firebaseSetupError));

}



class AgriThaiApp extends StatefulWidget {

  const AgriThaiApp({super.key, this.firebaseSetupError});



  final String? firebaseSetupError;



  @override

  State<AgriThaiApp> createState() => _AgriThaiAppState();

}



class _AgriThaiAppState extends State<AgriThaiApp> {

  static const String _localePrefKey = 'preferred_language_code';

  Locale _locale = const Locale('th');

  bool _isLocaleReady = false;

  bool _deepLinkStreamStarted = false;



  @override

  void initState() {

    super.initState();

    _loadLocalePreference();

  }



  @override

  void dispose() {

    AppDeepLinkCoordinator.instance.dispose();

    super.dispose();

  }



  Future<void> _loadLocalePreference() async {

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? storedCode = prefs.getString(_localePrefKey);

    final String resolvedCode;

    if (storedCode == 'th' || storedCode == 'en') {

      resolvedCode = storedCode!;

    } else {

      final String deviceCode =

          WidgetsBinding.instance.platformDispatcher.locale.languageCode;

      resolvedCode = (deviceCode == 'th' || deviceCode == 'en')

          ? deviceCode

          : 'en';

    }

    if (!mounted) return;

    setState(() {

      _locale = Locale(resolvedCode);

      _isLocaleReady = true;

    });

  }



  Future<void> _setLocale(Locale nextLocale) async {

    if (nextLocale == _locale) return;

    final String languageCode = nextLocale.languageCode;

    if (languageCode != 'th' && languageCode != 'en') return;

    setState(() => _locale = Locale(languageCode));

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString(_localePrefKey, languageCode);

  }



  @override

  Widget build(BuildContext context) {

    if (!_isLocaleReady) {

      return MaterialApp(

        title: 'AgriThai',

        debugShowCheckedModeBanner: false,

        home: Scaffold(

          backgroundColor: AppColors.white,

          body: Center(

            child: CircularProgressIndicator(color: AppColors.primaryGreen),

          ),

        ),

      );

    }



    return AppLocale(

      locale: _locale,

      setLocale: _setLocale,

      child: MaterialApp(

        navigatorKey: appNavigatorKey,

        title: 'AgriThai',

        debugShowCheckedModeBanner: false,

        theme: ThemeData(

          primaryColor: AppColors.primaryGreen,

          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryGreen),

          useMaterial3: true,

          bottomNavigationBarTheme: const BottomNavigationBarThemeData(

            backgroundColor: AppColors.white,

            selectedItemColor: AppColors.primaryGreen,

            unselectedItemColor: AppColors.black54,

            type: BottomNavigationBarType.fixed,

            showUnselectedLabels: true,

          ),

        ),

        supportedLocales: const [Locale('th'), Locale('en')],

        locale: _locale,

        localeResolutionCallback: (locale, supportedLocales) {

          if (locale == null) return const Locale('th');

          for (final supported in supportedLocales) {

            if (supported.languageCode == locale.languageCode) {

              return supported;

            }

          }

          return const Locale('th');

        },

        localizationsDelegates: const [

          GlobalMaterialLocalizations.delegate,

          GlobalWidgetsLocalizations.delegate,

          GlobalCupertinoLocalizations.delegate,

        ],

        initialRoute: widget.firebaseSetupError == null

            ? '/splash'

            : '/firebase-setup',

        routes: <String, WidgetBuilder>{

          '/firebase-setup': (_) => _FirebaseSetupScreen(

            errorMessage: widget.firebaseSetupError ?? '',

          ),

          '/splash': (_) => const SplashScreen(),

          '/login': (_) => const LoginScreen(),

          '/home': (_) => const HomeScreen(),

          '/create-listing': (_) => const CreateListingScreen(),

          '/my-market': (_) => const MyMarketScreen(),

          '/profile': (_) => const ProfileScreen(),

        },

        builder: (BuildContext context, Widget? child) {

          if (!_deepLinkStreamStarted) {

            _deepLinkStreamStarted = true;

            WidgetsBinding.instance.addPostFrameCallback((_) {

              AppDeepLinkCoordinator.instance.start();

            });

          }

          return child ?? const SizedBox.shrink();

        },

        onGenerateRoute: (settings) {

          if (settings.name == '/listing-detail') {

            final Object? args = settings.arguments;

            final String? listingId = switch (args) {

              String id => id,

              Map<String, dynamic> map => map['listingId'] as String?,

              _ => null,

            };

            if (listingId == null || listingId.isEmpty) {

              return MaterialPageRoute<void>(

                builder: (ctx) => _RouteErrorScreen(

                  message: AppText.t(

                    ctx,

                    'ไม่พบรหัสประกาศ',

                    'Missing listing ID.',

                  ),

                ),

              );

            }

            return MaterialPageRoute<void>(

              builder: (_) => ListingDetailScreen(listingId: listingId),

            );

          }

          if (settings.name == '/my-listings') {

            return MaterialPageRoute<void>(

              builder: (_) => const MyMarketScreen(),

            );

          }

          return null;

        },

      ),

    );

  }

}



class _RouteErrorScreen extends StatelessWidget {

  const _RouteErrorScreen({required this.message});



  final String message;



  @override

  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(

        backgroundColor: AppColors.primaryGreen,

        foregroundColor: AppColors.white,

        title: BrandedAppBarTitle(

          AppText.t(context, 'ไม่พบหน้า', 'Page Not Found'),

        ),

      ),

      body: Center(child: Text(message)),

    );

  }

}



class _FirebaseSetupScreen extends StatelessWidget {

  const _FirebaseSetupScreen({required this.errorMessage});



  final String errorMessage;



  @override

  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(

        backgroundColor: AppColors.primaryGreen,

        foregroundColor: AppColors.white,

        title: BrandedAppBarTitle(

          AppText.t(

            context,

            'ตั้งค่า Firebase ไม่ครบ',

            'Firebase Setup Required',

          ),

        ),

      ),

      body: Padding(

        padding: const EdgeInsets.all(16),

        child: Column(

          crossAxisAlignment: CrossAxisAlignment.start,

          children: <Widget>[

            Text(

              AppText.t(

                context,

                kIsWeb

                    ? 'Firebase ยังไม่ถูกตั้งค่าสำหรับเว็บในโปรเจกต์นี้'

                    : 'สาเหตุจอขาว: Firebase ยังไม่ถูกตั้งค่าสำหรับ Android ในโปรเจกต์นี้',

                kIsWeb

                    ? 'Firebase is not configured for web in this project.'

                    : 'Blank screen cause: Firebase is not configured for Android in this project.',

              ),

              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),

            ),

            const SizedBox(height: 12),

            Text(AppText.t(context, 'วิธีแก้ไข', 'How to fix')),

            const SizedBox(height: 6),

            if (kIsWeb) ...<Widget>[

              Text(

                AppText.t(

                  context,

                  '1) รัน flutterfire configure --platforms=web',

                  '1) Run flutterfire configure --platforms=web',

                ),

              ),

              Text(

                AppText.t(

                  context,

                  '2) ตรวจ lib/firebase_options.dart มี web',

                  '2) Ensure lib/firebase_options.dart includes web',

                ),

              ),

            ] else ...<Widget>[

              Text(

                AppText.t(

                  context,

                  '1) รัน flutterfire configure',

                  '1) Run flutterfire configure',

                ),

              ),

              Text(

                AppText.t(

                  context,

                  '2) เลือก Android app id: com.agri.thai.agrithai',

                  '2) Select Android app id: com.agri.thai.agrithai',

                ),

              ),

              Text(

                AppText.t(

                  context,

                  '3) ให้ได้ไฟล์ lib/firebase_options.dart ที่มี android',

                  '3) Generate lib/firebase_options.dart with android options',

                ),

              ),

              Text(

                AppText.t(

                  context,

                  '4) ให้มีไฟล์ android/app/google-services.json',

                  '4) Ensure android/app/google-services.json exists',

                ),

              ),

            ],

            const SizedBox(height: 12),

            Text(

              '${AppText.t(context, 'Error', 'Error')}:\n$errorMessage',

              style: const TextStyle(color: AppColors.black54),

            ),

          ],

        ),

      ),

    );

  }

}


