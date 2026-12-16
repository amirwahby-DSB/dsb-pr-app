import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'services/locale_service.dart';
import 'services/app_strings.dart';
import 'screens/dashboard_screen.dart';
import 'screens/services_catalog_screen.dart';
import 'screens/requests_list_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/login_screen.dart';
import 'screens/language_select_screen.dart';
import 'screens/company_register_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  try {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  } catch (_) {
    // لو الدخول المجهول فشل، التطبيق يكمل شغل عادي
  }
  runApp(const DSBAApp());
}

class DSBAApp extends StatefulWidget {
  const DSBAApp({super.key});
  @override
  State<DSBAApp> createState() => _DSBAAppState();
}

class _DSBAAppState extends State<DSBAApp> {
  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lang = LocaleService.instance.language;
    final localeCode = switch (lang) {
      AppLanguage.ar => 'ar',
      AppLanguage.en => 'en',
      AppLanguage.de => 'de',
    };
    final isRtl = lang == AppLanguage.ar;
    final portalTitle = switch (lang) {
      AppLanguage.ar => 'بوابة مكتب العلاقات العامة',
      AppLanguage.en => 'Public Relations Office Portal',
      AppLanguage.de => 'Portal des PR-Büros',
    };
    final schoolName = switch (lang) {
      AppLanguage.ar => 'المدرسة الألمانية سان شارل بورومي بالإسكندرية',
      AppLanguage.en => 'Deutsche Schule der Borromäerinnen Alexandria',
      AppLanguage.de => 'Deutsche Schule der Borromäerinnen Alexandria',
    };
    // رابط تسجيل الشركات: https://dsba-pr-app.web.app/#/company-register
    final isCompanyLink = Uri.base.fragment.startsWith('/company-register');
    return MaterialApp(
      title: 'DSBA PR & Operations Portal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(localeCode),
      // خلفية متدرجة خفيفة جداً وراء كل شاشة في التطبيق، وفوقها شريط
      // الهوية (لوجو المدرسة + بوابة مكتب العلاقات العامة) ثابت في كل الشاشات.
      builder: (context, child) {
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: DSBAColors.backgroundGradient,
            ),
          ),
          child: Column(
            children: [
              Directionality(
                textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                child: Material(
                  color: Colors.white,
                  child: SafeArea(
                    bottom: false,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFEEEEEE)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/branding/dsba_logo.jpg',
                            width: 30,
                            height: 30,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(width: 30, height: 30),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  portalTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: DSBAColors.primaryCrimson,
                                  ),
                                ),
                                Text(
                                  schoolName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: DSBAColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        );
      },
      home: isCompanyLink ? const CompanyRegisterScreen() : const LanguageSelectScreen(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  // IMPORTANT: none of these are `const`. Each screen reads
  // AppStrings/locale-dependent text at build time. A const widget
  // is a single canonical instance reused forever — Flutter skips
  // calling build() again on an unchanged const instance even if
  // the surrounding list is rebuilt. Creating a genuinely new
  // instance every time (no const) forces Flutter to rebuild each
  // tab whenever RootShell rebuilds (e.g. on locale change), so
  // translated text updates correctly across every tab.
  List<Widget> get _tabs => [
        DashboardScreen(),
        ServicesCatalogScreen(),
        RequestsListScreen(),
        ChatScreen(threadId: 'general_pr_office'),
        SettingsScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    final isRtl = LocaleService.instance.language == AppLanguage.ar;
    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: IndexedStack(index: _index, children: _tabs),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          items: [
            BottomNavigationBarItem(icon: const Icon(Icons.home_outlined), label: AppStrings.home),
            BottomNavigationBarItem(icon: const Icon(Icons.menu_book_outlined), label: AppStrings.services),
            BottomNavigationBarItem(icon: const Icon(Icons.assignment_outlined), label: AppStrings.requests),
            BottomNavigationBarItem(icon: const Icon(Icons.chat_bubble_outline), label: AppStrings.chat),
            BottomNavigationBarItem(icon: const Icon(Icons.more_horiz), label: AppStrings.more),
          ],
        ),
      ),
    );
  }
}
