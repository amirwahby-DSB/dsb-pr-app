import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';
import 'request_form_strings.dart';

/// نصوص إضافية لخانة اسم المدرس وحفظ الطلب (AR/EN/DE)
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
}

/// Step 1: Pillar/service selection
/// Step 2: Dynamic details form
/// Step 3: Attachments
/// Step 4: Review & Submit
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
  String _priority = 'normal';
  final List<String> _attachedFiles = [];

  @override
  void initState() {
    super.initState();
    _pillar = widget.preselectedPillar;
    if (widget.preselectedService != null) {
      _titleController.text = widget.preselectedService!;
    }
  }

  @override
  void dispose() {
    _teacherController.dispose();
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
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
        dynamicFields: {'priority': _priority},
      );
      await FirebaseFirestore.instance
          .collection('requests')
          .doc(requestId)
          .set(newRequest.toJson());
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
          decoration: InputDecoration(labelText:
