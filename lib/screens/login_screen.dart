import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../services/mock_data_service.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';
import '../main.dart';

enum _Mode { loading, login, setup, setupDone }

/// دخول بالكود: خانة واحدة. الأكواد في access_codes/{code}
/// والجلسة على الجهاز في sessions/{uid} (يفضل مسجّل دخول).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _db = FirebaseFirestore.instance;
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  _Mode _mode = _Mode.loading;
  bool _busy = false;
  String? _error;
  String _newCode = '';
  AppUser? _newUser;

  AppLanguage get _lang => LocaleService.instance.language;

  String _s(String ar, String en, String de) => switch (_lang) {
        AppLanguage.ar => ar,
        AppLanguage.en => en,
        AppLanguage.de => de,
      };

  String get _connectionError => _s(
        'تعذر الاتصال، تأكد من الإنترنت وحاول مرة أخرى',
        'Connection problem, check your internet and try again',
        'Verbindungsproblem, bitte Internet prüfen und erneut versuchen',
      );

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  AppUser _userFromData(String code, Map<String, dynamic> d) {
    final roleId = d['role'] as String? ?? 'faculty';
    final role = UserRole.values
        .firstWhere((r) => r.id == roleId, orElse: () => UserRole.faculty);
    final name = d['fullName'] as String? ?? code;
    return AppUser(
      userId: code,
      fullName: name,
      fullNameAr: d['fullNameAr'] as String? ?? name,
      email: '',
      role: role,
      preferredLanguage: 'ar',
    );
  }

  Future<AppUser?> _loadUser(String code) async {
    if (code.isEmpty || code.contains('/')) return null;
    final doc = await _db.collection('access_codes').doc(code).get();
    final data = doc.data();
    if (!doc.exists || data == null || data['active'] == false) return null;
    return _userFromData(code, data);
  }

  Future<void> _saveSession(String code, String roleId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('sessions').doc(uid).set({
      'code': code,
      'role': roleId,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  void _enter(AppUser u) {
    if (!mounted) return;
    MockDataService.instance.setCurrentUser(u);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const RootShell()),
    );
  }

  Future<void> _init() async {
    try {
      var user = FirebaseAuth.instance.currentUser;
      user ??= (await FirebaseAuth.instance.signInAnonymously()).user;
      final uid = user?.uid;
      if (uid != null) {
        final session = await _db.collection('sessions').doc(uid).get();
        final code = session.data()?['code'] as String?;
        if (code != null) {
          final u = await _loadUser(code);
          if (u != null) {
            _enter(u);
            return;
          }
        }
      }
      final any = await _db.collection('access_codes').limit(1).get();
      if (!mounted) return;
      setState(() => _mode = any.docs.isEmpty ? _Mode.setup : _Mode.login);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mode = _Mode.login;
        _error = _connectionError;
      });
    }
  }

  Future<void> _login() async {
    final code = _codeController.text.trim().toLowerCase();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final u = await _loadUser(code);
      if (u == null) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = _s(
            'الكود غير صحيح أو غير مفعّل',
            'Invalid or inactive code',
            'Ungültiger oder inaktiver Code',
          );
        });
        return;
      }
      await _saveSession(code, u.role.id);
      if (!mounted) return;
      setState(() => _busy = false);
      _enter(u);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _connectionError;
      });
    }
  }

  String _generateCode() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    final part = List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
    return 'dsba-$part';
  }

  Future<void> _createAdmin() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = _generateCode();
      await _db.collection('access_codes').doc(code).set({
        'fullName': name,
        'fullNameAr': name,
        'role': 'pr_admin',
        'active': true,
        'createdAt': DateTime.now().toIso8601String(),
      });
      await _saveSession(code, 'pr_admin');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _newCode = code;
        _newUser = _userFromData(
            code, {'fullName': name, 'fullNameAr': name, 'role': 'pr_admin'});
        _mode = _Mode.setupDone;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _connectionError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = _lang == AppLanguage.ar;
    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(_s('الدخول', 'Sign in', 'Anmelden'))),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: _body(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_mode) {
      case _Mode.loading:
        return const CircularProgressIndicator();
      case _Mode.login:
        return _loginView();
      case _Mode.setup:
        return _setupView();
      case _Mode.setupDone:
        return _setupDoneView();
    }
  }

  Widget _errorText() {
    if (_error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        _error!,
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.red.shade700, fontSize: 13),
      ),
    );
  }

  Widget _busyChild(String label) {
    return _busy
        ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label);
  }

  Widget _loginView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_outline, size: 56, color: DSBAColors.primaryCrimson),
        const SizedBox(height: 16),
        Text(
          _s('أدخل كود الدخول الخاص بك', 'Enter your access code',
              'Geben Sie Ihren Zugangscode ein'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          _s('الكود يصلك من مكتب العلاقات العامة', 'You receive the code from the PR office',
              'Den Code erhalten Sie vom PR-Büro'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _codeController,
          autocorrect: false,
          enableSuggestions: false,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          onSubmitted: (_) => _login(),
          decoration: const InputDecoration(hintText: 'dsba-xxxxxx'),
        ),
        _errorText(),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : _login,
            child: _busyChild(_s('دخول', 'Sign in', 'Anmelden')),
          ),
        ),
      ],
    );
  }

  Widget _setupView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.admin_panel_settings_outlined,
            size: 56, color: DSBAColors.primaryCrimson),
        const SizedBox(height: 16),
        Text(
          _s('الإعداد الأول', 'First-time setup', 'Ersteinrichtung'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          _s(
            'لا يوجد أي كود بعد. اكتب اسمك لإنشاء كود الإدارة الخاص بك.',
            'There are no codes yet. Enter your name to create the admin code.',
            'Es gibt noch keine Codes. Name eingeben, um den Admin-Code zu erstellen.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: _s('الاسم', 'Name', 'Name'),
          ),
        ),
        _errorText(),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : _createAdmin,
            child: _busyChild(_s('إنشاء كود الإدارة', 'Create admin code',
                'Admin-Code erstellen')),
          ),
        ),
      ],
    );
  }

  Widget _setupDoneView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle_outline, size: 56, color: DSBAColors.success),
        const SizedBox(height: 16),
        Text(
          _s('تم إنشاء كود الإدارة', 'Admin code created', 'Admin-Code erstellt'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: SelectableText(
            _newCode,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _s(
            'احفظ هذا الكود في مكان آمن. ستحتاجه لو دخلت من جهاز آخر.',
            'Save this code somewhere safe. You will need it on another device.',
            'Speichern Sie diesen Code sicher. Sie brauchen ihn auf einem anderen Gerät.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Clipboard.setData(ClipboardData(text: _newCode)),
          icon: const Icon(Icons.copy_outlined),
          label: Text(_s('نسخ الكود', 'Copy code', 'Code kopieren')),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => _enter(_newUser!),
            child: Text(_s('متابعة', 'Continue', 'Weiter')),
          ),
        ),
      ],
    );
  }
}
