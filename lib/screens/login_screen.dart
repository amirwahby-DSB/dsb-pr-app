import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../services/mock_data_service.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';
import '../main.dart';

enum _Mode { loading, login }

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
  _Mode _mode = _Mode.loading;
  bool _busy = false;
  String? _error;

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
    } catch (_) {
      // لا توجد جلسة صالحة: نعرض شاشة إدخال الكود
    }
    if (!mounted) return;
    setState(() => _mode = _Mode.login);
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
              child: _mode == _Mode.loading
                  ? const CircularProgressIndicator()
                  : _loginView(),
            ),
          ),
        ),
      ),
    );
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
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red.shade700, fontSize: 13),
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : _login,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_s('دخول', 'Sign in', 'Anmelden')),
          ),
        ),
      ],
    );
  }
}
