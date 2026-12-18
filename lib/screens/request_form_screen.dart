import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'request_form_strings.dart';

/// نصوص إضافية (AR/EN/DE) لخانة اسم المدرس وحفظ الطلب وروابط المرفقات
class _ExtraStrings {
  static String _s(String ar, String en, String de) =>
      switch (LocaleService.instance.language) {
        AppLanguage.ar => ar,
        AppLanguage.en => en,
        AppLanguage.de => de,
      };

  static String get teacherLabel => _s('اسم المدرس مقدم الطلب',
      'Requesting teacher name', 'Name der anfragenden Lehrkraft');
  static String get enterTeacherFirst => _s('من فضلك اكتب اسم المدرس أولاً',
      'Please enter the teacher name first',
      'Bitte zuerst den Namen der Lehrkraft eingeben');
  static String get reviewTeacher => _s('المدرس', 'Teacher', 'Lehrkraft');
  static String get saveError => _s('تعذر حفظ الطلب، حاول مرة أخرى',
      'Could not save the request, please try again',
      'Anfrage konnte nicht gespeichert werden, bitte erneut versuchen');
  static String get attachmentsHeaderOptional => _s(
      'المرفقات (اختياري)', 'Attachments (optional)', 'Anhänge (optional)');
  static String get skipHint => _s('مش محتاج مرفقات؟ اضغط «التالي» للمتابعة.',
      'No attachments needed? Tap "Next" to continue.',
      'Keine Anhänge nötig? Tippen Sie auf „Weiter“.');
  static String get noAttachments =>
      _s('بدون مرفقات', 'No attachments', 'Keine Anhänge');
  static String get linkHelp => _s(
      'ارفع الصورة أو الملف على Google Drive، واضبط المشاركة على «أي شخص لديه الرابط» (أو شاركه مع مكتب العلاقات العامة)، ثم الصق الرابط هنا.',
      'Upload the photo or file to Google Drive, set sharing to "Anyone with the link" (or share it with the PR office), then paste the link here.',
      'Laden Sie das Foto oder die Datei in Google Drive hoch, stellen Sie die Freigabe auf „Jeder mit dem Link“ (oder teilen Sie sie mit dem PR-Büro) und fügen Sie den Link hier ein.');
  static String get linkLabel =>
      _s('رابط الملف', 'File link', 'Link zur Datei');
  static String get addLink =>
      _s('إضافة الرابط', 'Add link', 'Link hinzufügen');
  static String get invalidLink => _s('الرابط غير صحيح، لازم يبدأ بـ http أو https',
      'Invalid link, it must start with http or https',
      'Ungültiger Link, er muss mit http oder https beginnen');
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

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  bool _isLink(String s) => s.startsWith('http://') || s.startsWith('https://');

  void _addLink() {
    final link = _linkController.text.trim();
    if (!_isLink(link)) {
      _snack(_ExtraStrings.invalidLink);
      return;
    }
    setState(() {
      _links.add(link);
      _linkController.clear();
    });
  }

  void _next() {
    if (_step == 0 && _pillar == null) {
      _snack(RequestFormStrings.selectPillarFirst);
      return;
    }
    if (_step == 1 && _teacherController.text.trim().isEmpty) {
      _snack(_ExtraStrings.enterTeacherFirst);
      return;
    }
    if (_step == 1 && _titleController.text.trim().isEmpty) {
      _snack(RequestFormStrings.enterTitleFirst);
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
      final allLinks = [..._links, if (_isLink(pending)) pending];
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
        dynamicFields: {'priority': _priority, 'attachmentLinks': allLinks},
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
      _snack(_ExtraStrings.saveError);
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
                  child: Text(_step == 3
                      ? RequestFormStrings.submitRequest
                      : RequestFormStrings.next),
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
        Text(RequestFormStrings.detailsHeader,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        TextField(
          controller: _teacherController,
          decoration: InputDecoration(labelText: _ExtraStrings.teacherLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _titleController,
          decoration: InputDecoration(labelText: RequestFormStrings.requestTitleLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descController,
          maxLines: 4,
          decoration: InputDecoration(labelText: RequestFormStrings.descriptionLabel),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _priority,
          decoration: InputDecoration(labelText: RequestFormStrings.priorityLabel),
          items: [
            DropdownMenuItem(value: 'low', child: Text(RequestFormStrings.priorityLow)),
            DropdownMenuItem(value: 'normal', child: Text(RequestFormStrings.priorityNormal)),
            DropdownMenuItem(value: 'high', child: Text(RequestFormStrings.priorityHigh)),
            DropdownMenuItem(value: 'urgent', child: Text(RequestFormStrings.priorityUrgent)),
          ],
          onChanged: (v) => setState(() => _priority = v ?? 'normal'),
        ),
      ],
    );
  }

  Widget _attachmentsStep() {
    return ListView(
      children: [
        Text(_ExtraStrings.attachmentsHeaderOptional,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 4),
        Text(
          _ExtraStrings.skipHint,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: DSBAColors.primaryCrimson),
        ),
        const SizedBox(height: 8),
        Text(
          _ExtraStrings.linkHelp,
          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted, height: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _linkController,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: _ExtraStrings.linkLabel,
            hintText: 'https://drive.google.com/...',
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: _addLink,
            icon: const Icon(Icons.add_link),
            label: Text(_ExtraStrings.addLink),
          ),
        ),
        const SizedBox(height: 8),
        ..._links.map((l) => Card(
              child: ListTile(
                leading: const Icon(Icons.link),
                title: Text(
                  l,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _links.remove(l)),
                ),
              ),
            )),
      ],
    );
  }

  Widget _reviewStep() {
    final teacher = _teacherController.text;
    final desc = _descController.text;
    return ListView(
      children: [
        Text(RequestFormStrings.reviewHeader,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _reviewRow(RequestFormStrings.reviewPillar,
                    _pillar?.title ?? RequestFormStrings.noValue),
                _reviewRow(_ExtraStrings.reviewTeacher,
                    teacher.isEmpty ? RequestFormStrings.noValue : teacher),
                _reviewRow(RequestFormStrings.reviewTitle, _titleController.text),
                _reviewRow(RequestFormStrings.reviewDescription,
                    desc.isEmpty ? RequestFormStrings.noValue : desc),
                _reviewRow(RequestFormStrings.priorityLabel,
                    RequestFormStrings.priorityDisplay(_priority)),
                _reviewRow(
                  RequestFormStrings.reviewAttachments,
                  _links.isEmpty
                      ? _ExtraStrings.noAttachments
                      : RequestFormStrings.filesCount(_links.length),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 90,
              child: Text(label,
                  style: const TextStyle(color: DSBAColors.textMuted, fontSize: 12))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  final int step;
  const _StepIndicator({required this.step});

  @override
  Widget build(BuildContext context) {
    final labels = [
      RequestFormStrings.stepPillar,
      RequestFormStrings.stepDetails,
      RequestFormStrings.stepAttachments,
      RequestFormStrings.stepReview,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = i <= step;
          return Expanded(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor:
                      active ? DSBAColors.primaryCrimson : const Color(0xFFE0E0E0),
                  child: Text('${i + 1}',
                      style: TextStyle(
                          color: active ? Colors.white : DSBAColors.textMuted, fontSize: 12)),
                ),
                const SizedBox(height: 4),
                Text(labels[i], style: const TextStyle(fontSize: 10)),
              ],
            ),
          );
        }),
      ),
    );
  }
}
