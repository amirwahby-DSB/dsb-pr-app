import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'request_form_strings.dart';

/// نصوص إضافية لخانة اسم المدرس وحفظ الطلب وروابط المرفقات (AR/EN/DE)
class _ExtraStrings {
  static String get teacherLabel {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'اسم المدرس مقدم الطلب';
      case AppLanguage.en:
        return 'Requesting teacher name';
      case AppLanguage.de:
        return 'Name der anfragenden Lehrkraft';
    }
  }

  static String get enterTeacherFirst {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'من فضلك اكتب اسم المدرس أولاً';
      case AppLanguage.en:
        return 'Please enter the teacher name first';
      case AppLanguage.de:
        return 'Bitte zuerst den Namen der Lehrkraft eingeben';
    }
  }

  static String get reviewTeacher {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'المدرس';
      case AppLanguage.en:
        return 'Teacher';
      case AppLanguage.de:
        return 'Lehrkraft';
    }
  }

  static String get saveError {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'تعذر حفظ الطلب، حاول مرة أخرى';
      case AppLanguage.en:
        return 'Could not save the request, please try again';
      case AppLanguage.de:
        return 'Anfrage konnte nicht gespeichert werden, bitte erneut versuchen';
    }
  }

  static String get attachmentsHeaderOptional {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'المرفقات (اختياري)';
      case AppLanguage.en:
        return 'Attachments (optional)';
      case AppLanguage.de:
        return 'Anhänge (optional)';
    }
  }

  static String get skipHint {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'مش محتاج مرفقات؟ اضغط «التالي» للمتابعة.';
      case AppLanguage.en:
        return 'No attachments needed? Tap "Next" to continue.';
      case AppLanguage.de:
        return 'Keine Anhänge nötig? Tippen Sie auf „Weiter“.';
    }
  }

  static String get noAttachments {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'بدون مرفقات';
      case AppLanguage.en:
        return 'No attachments';
      case AppLanguage.de:
        return 'Keine Anhänge';
    }
  }

  static String get linkHelp {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'ارفع الصورة أو الملف على Google Drive، واضبط المشاركة على «أي شخص لديه الرابط» (أو شاركه مع مكتب العلاقات العامة)، ثم الصق الرابط هنا.';
      case AppLanguage.en:
        return 'Upload the photo or file to Google Drive, set sharing to "Anyone with the link" (or share it with the PR office), then paste the link here.';
      case AppLanguage.de:
        return 'Laden Sie das Foto oder die Datei in Google Drive hoch, stellen Sie die Freigabe auf „Jeder mit dem Link“ (oder teilen Sie sie mit dem PR-Büro) und fügen Sie den Link hier ein.';
    }
  }

  static String get linkLabel {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'رابط الملف';
      case AppLanguage.en:
        return 'File link';
      case AppLanguage.de:
        return 'Link zur Datei';
    }
  }

  static String get addLink {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'إضافة الرابط';
      case AppLanguage.en:
        return 'Add link';
      case AppLanguage.de:
        return 'Link hinzufügen';
    }
  }

  static String get invalidLink {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return 'الرابط غير صحيح، لازم يبدأ بـ http أو https';
      case AppLanguage.en:
        return 'Invalid link, it must start with http or https';
      case AppLanguage.de:
        return 'Ungültiger Link, er muss mit http oder https beginnen';
    }
  }
}

class RequestFormScreen extends StatefulWidget {
  final Pillar? preselectedPillar;
  final String? preselectedService;

  const RequestFormScreen({super.key, this.preselectedPillar, this.preselectedService});

  @override
  State<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends State<RequestFormScreen> {
  int _step = 0;
  bool _saving = false;
  Pillar? _pillar;
  final _teacherController = TextEditingController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _linkController = TextEditingController();
  String _priority = 'normal';
  final List<String> _links = [];

  @override
  void initState() {
    super.initState();
    _pillar = widget.preselectedPillar;
    if (widget.preselectedService != null) {
      _titleController.text = widget.preselectedService!;
    }
    // نعبّي اسم المدرس تلقائياً من حساب الداخل (ويقدر يعدّله)
    final me = MockDataService.instance.currentUser;
    _teacherController.text = LocaleService.instance.language == AppLanguage.ar
        ? me.fullNameAr
        : me.fullName;
  }

  @override
  void dispose() {
    _teacherController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  void _addLink() {
    final link = _linkController.text.trim();
    if (!(link.startsWith('http://') || link.startsWith('https://'))) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_ExtraStrings.invalidLink)));
      return;
    }
    setState(() {
      _links.add(link);
      _linkController.clear();
    });
  }

  void _next() {
    if (_step == 0 && _pillar == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(RequestFormStrings.selectPillarFirst)));
      return;
    }
    if (_step == 1 && _teacherController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_ExtraStrings.enterTeacherFirst)));
      return;
    }
    if (_step == 1 && _titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(RequestFormStrings.enterTitleFirst)));
      return;
    }
    // الخطوة 3 (المرفقات) اختيارية: لا يوجد أي شرط للمتابعة منها
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final requestId = 'PR-${DateTime.now().millisecondsSinceEpoch}';
      // لو المدرس كتب رابط ونسي يدوس "إضافة الرابط" نضيفه تلقائياً
      final pending = _linkController.text.trim();
      final allLinks = [
        ..._links,
        if (pending.startsWith('http://') || pending.startsWith('https://')) pending,
      ];
      final newRequest = PRRequest(
        requestId: requestId,
        pillar: _pillar!,
        serviceType: _titleController.text.trim(),
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        requesterId: FirebaseAuth.instance.currentUser?.uid ?? 'unknown',
        requesterName: _teacherController.text.trim(),
        status: RequestStatus.pending,
        createdAt: DateTime.now(),
        dynamicFields: {
          'priority': _priority,
          'attachmentLinks': allLinks,
        },
      );
      // ownerCode = كود دخول صاحب الطلب (يربط الطلب بالمدرس مش بالجهاز)
      final json = newRequest.toJson();
      json['ownerCode'] = MockDataService.instance.currentUser.userId;
      await FirebaseFirestore.instance
          .collection('requests')
          .doc(requestId)
          .set(json);
      if (!mounted) return;
      setState(() => _saving = false);
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(RequestFormStrings.submittedTitle),
          content: Text(RequestFormStrings.submittedBody),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: Text(RequestFormStrings.ok),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_ExtraStrings.saveError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(RequestFormStrings.newRequestTitle)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_step > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => setState(() => _step--),
                    child: Text(RequestFormStrings.previous),
                  ),
                ),
              if (_step > 0) const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _saving ? null : _next,
                  child: Text(_step == 3 ? RequestFormStrings.submitRequest : RequestFormStrings.next),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _StepIndicator(step: _step),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: IndexedStack(
                index: _step,
                children: [
                  _pillarStep(),
                  _detailsStep(),
                  _attachmentsStep(),
                  _reviewStep(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillarStep() {
    return ListView(
      children: [
        Text(RequestFormStrings.choosePillarHeader,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        ...Pillar.values.map((p) => RadioListTile<Pillar>(
              value: p,
              groupValue: _pillar,
              onChanged: (v) => setState(() => _pillar = v),
              title: Text(p.title),
              activeColor: DSBAColors.primaryCrimson,
            )),
      ],
    );
  }

  Widget _detailsStep() {
    return ListView(
      children: [
        Text(RequestFormStrings.detailsHeader, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        TextField(
          controller: _teacherController,
          decoration: InputDecoration(labelTex
