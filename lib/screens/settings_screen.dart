import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../services/mock_data_service.dart';
import '../services/locale_service.dart';
import '../services/app_strings.dart';
import '../theme/app_theme.dart';
import 'about_footer_widget.dart';
import 'access_codes_screen.dart';
import 'executive_dashboard_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _dashboardTitle(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'لوحة التقارير التنفيذية',
        AppLanguage.en => 'Executive Dashboard',
        AppLanguage.de => 'Führungs-Dashboard',
      };

  String _dashboardSubtitle(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'Module C — للإدارة ومسؤول العلاقات العامة فقط',
        AppLanguage.en => 'Module C — Leadership & PR Officer only',
        AppLanguage.de => 'Modul C — Nur Schulleitung & PR-Beauftragter',
      };

  String _codesTitle(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'أكواد الدخول',
        AppLanguage.en => 'Access codes',
        AppLanguage.de => 'Zugangscodes',
      };

  String _codesSubtitle(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'إصدار وإيقاف أكواد دخول المدرسين والموظفين',
        AppLanguage.en => 'Issue and deactivate access codes for teachers and staff',
        AppLanguage.de => 'Zugangscodes für Lehrkräfte und Mitarbeitende verwalten',
      };

  String _logoutLabel(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'تسجيل خروج',
        AppLanguage.en => 'Log out',
        AppLanguage.de => 'Abmelden',
      };

  String _logoutConfirmTitle(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'تسجيل خروج؟',
        AppLanguage.en => 'Log out?',
        AppLanguage.de => 'Abmelden?',
      };

  String _logoutConfirmBody(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'هترجع لشاشة إدخال كود الدخول.',
        AppLanguage.en => 'You will return to the access code screen.',
        AppLanguage.de => 'Sie kehren zur Code-Eingabe zurück.',
      };

  String _cancel(AppLanguage lang) => switch (lang) {
        AppLanguage.ar => 'إلغاء',
        AppLanguage.en => 'Cancel',
        AppLanguage.de => 'Abbrechen',
      };

  /// يمسح جلسة الجهاز المحفوظة عشان الدخول بالكود يتطلب كود جديد.
  Future<void> _clearSession() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await FirebaseFirestore.instance.collection('sessions').doc(uid).delete();
      }
    } catch (_) {
      // لو فشل المسح نكمل الخروج برضه
    }
  }

  void _confirmLogout(BuildContext context, AppLanguage lang) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_logoutConfirmTitle(lang)),
        content: Text(_logoutConfirmBody(lang)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_cancel(lang)),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx); // يقفل الـ dialog
              await _clearSession();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false, // يمسح كل الشاشات اللي فاتت عشان مايرجعش بزرار الرجوع
              );
            },
            child: Text(_logoutLabel(lang)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = MockDataService.instance.currentUser;
    final lang = LocaleService.instance.language;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user.role.canViewDashboard)
            Card(
              child: ListTile(
                leading: const Icon(Icons.bar_chart_outlined),
                title: Text(_dashboardTitle(lang)),
                subtitle: Text(_dashboardSubtitle(lang)),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ExecutiveDashboardScreen()),
                ),
              ),
            ),
          if (user.role == UserRole.prAdmin)
            Card(
              child: ListTile(
                leading: const Icon(Icons.vpn_key_outlined),
                title: Text(_codesTitle(lang)),
                subtitle: Text(_codesSubtitle(lang)),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AccessCodesScreen()),
                ),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(AppStrings.notifications),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout_outlined, color: DSBAColors.primaryCrimson),
              title: Text(
                _logoutLabel(lang),
                style: const TextStyle(color: DSBAColors.primaryCrimson, fontWeight: FontWeight.w600),
              ),
              onTap: () => _confirmLogout(context, lang),
            ),
          ),
          const SizedBox(height: 24),
          const AboutFooter(),
        ],
      ),
    );
  }
}
