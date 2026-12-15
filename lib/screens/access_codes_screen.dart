import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';

const _roleIds = ['faculty', 'staff', 'pr_staff', 'pr_admin', 'leadership'];

/// إدارة أكواد الدخول — لإدارة العلاقات العامة فقط.
/// الأكواد في access_codes/{code}: fullName, fullNameAr, role, active, createdAt.
class AccessCodesScreen extends StatefulWidget {
  const AccessCodesScreen({super.key});

  @override
  State<AccessCodesScreen> createState() => _AccessCodesScreenState();
}

class _AccessCodesScreenState extends State<AccessCodesScreen> {
  final _db = FirebaseFirestore.instance;

  AppLanguage get _lang => LocaleService.instance.language;

  String _s(String ar, String en, String de) => switch (_lang) {
        AppLanguage.ar => ar,
        AppLanguage.en => en,
        AppLanguage.de => de,
      };

  String _roleLabel(String roleId) => switch (roleId) {
        'faculty' => _s('مدرس / هيئة تدريس', 'Teacher / Faculty', 'Lehrkraft'),
        'staff' => _s('موظف', 'Staff', 'Mitarbeiter'),
        'pr_staff' => _s('موظف علاقات عامة', 'PR Staff', 'PR-Mitarbeiter'),
        'pr_admin' => _s('إدارة العلاقات العامة', 'PR Admin', 'PR-Leitung'),
        'leadership' => _s('قيادة عليا', 'Leadership', 'Schulleitung'),
        _ => roleId,
      };

  String _generateCode() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    final part = List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
    return 'dsba-$part';
  }

  String _shareMessage(String code) => _s(
        'كود الدخول إلى بورتال المدرسة: $code\nالرابط: https://dsba-pr-app.web.app',
        'Your access code for the school portal: $code\nLink: https://dsba-pr-app.web.app',
        'Ihr Zugangscode für das Schulportal: $code\nLink: https://dsba-pr-app.web.app',
      );

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String get _errorText => _s(
        'تعذر الحفظ، حاول مرة أخرى',
        'Could not save, please try again',
        'Speichern fehlgeschlagen, bitte erneut versuchen',
      );

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack(_s('تم النسخ', 'Copied', 'Kopiert'));
  }

  Future<void> _addCode() async {
    final nameController = TextEditingController();
    String role = 'faculty';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(_s('إضافة كود جديد', 'Add new code', 'Neuen Code hinzufügen')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: _s('الاسم', 'Name', 'Name')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: InputDecoration(labelText: _s('الدور', 'Role', 'Rolle')),
                items: _roleIds
                    .map((r) => DropdownMenuItem(value: r, child: Text(_roleLabel(r))))
                    .toList(),
                onChanged: (v) => setLocal(() => role = v ?? 'faculty'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_s('إلغاء', 'Cancel', 'Abbrechen')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_s('إنشاء', 'Create', 'Erstellen')),
            ),
          ],
        ),
      ),
    );
    final name = nameController.text.trim();
    if (ok != true || name.isEmpty) return;
    final code = _generateCode();
    try {
      await _db.collection('access_codes').doc(code).set({
        'fullName': name,
        'fullNameAr': name,
        'role': role,
        'active': true,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      _showCode(name, code);
    } catch (_) {
      _snack(_errorText);
    }
  }

  void _showCode(String name, String code) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_s('تم إنشاء الكود', 'Code created', 'Code erstellt')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            SelectableText(
              code,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _copy(code),
            child: Text(_s('نسخ الكود', 'Copy code', 'Code kopieren')),
          ),
          TextButton(
            onPressed: () => _copy(_shareMessage(code)),
            child: Text(_s('نسخ رسالة جاهزة', 'Copy ready message', 'Nachricht kopieren')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_s('إغلاق', 'Close', 'Schließen')),
          ),
        ],
      ),
    );
  }

  Future<void> _setActive(String code, bool value) async {
    try {
      await _db.collection('access_codes').doc(code).update({'active': value});
    } catch (_) {
      _snack(_errorText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = MockDataService.instance.currentUser;
    final title = _s('أكواد الدخول', 'Access codes', 'Zugangscodes');

    if (me.role != UserRole.prAdmin) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _s('غير مسموح لك بالدخول إلى هذه الشاشة', 'You do not have access to this screen',
                  'Sie haben keinen Zugriff auf diesen Bildschirm'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: DSBAColors.textMuted),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCode,
        backgroundColor: DSBAColors.primaryCrimson,
        icon: const Icon(Icons.add),
        label: Text(_s('إضافة كود', 'Add code', 'Code hinzufügen')),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('access_codes').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                _s('تعذر تحميل الأكواد', 'Could not load codes', 'Codes konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) => ((b.data()['createdAt'] as String?) ?? '')
                .compareTo((a.data()['createdAt'] as String?) ?? ''));
          if (docs.isEmpty) {
            return Center(
              child: Text(
                _s('لا توجد أكواد بعد', 'No codes yet', 'Noch keine Codes'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = docs[i];
              final data = d.data();
              final code = d.id;
              final name = (data['fullName'] as String?) ?? code;
              final role = (data['role'] as String?) ?? 'faculty';
              final active = data['active'] != false;
              final isMine = code == me.userId;
              return Card(
                child: ListTile(
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_roleLabel(role), style: const TextStyle(fontSize: 12)),
                      SelectableText(
                        code,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.copy_outlined),
                        tooltip: _s('نسخ رسالة جاهزة', 'Copy ready message', 'Nachricht kopieren'),
                        onPressed: () => _copy(_shareMessage(code)),
                      ),
                      Switch(
                        value: active,
                        onChanged: isMine ? null : (v) => _setActive(code, v),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
