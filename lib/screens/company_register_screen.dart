import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../theme/app_theme.dart';

const _serviceIds = ['transportation', 'meals', 'hotel', 'guide', 'tickets', 'other'];

/// صفحة تسجيل شركات السياحة — الشركة تختار العربية أو الإنجليزية.
/// الملخص العام (يشمل رقم وتصنيف الرخصة والخدمات وتاريخ الشركة مع المدرسة)
/// في companies/{id}، والبيانات الخاصة في companies/{id}/private/details،
/// وتبدأ الحالة "pending".
class CompanyRegisterScreen extends StatefulWidget {
  const CompanyRegisterScreen({super.key});

  @override
  State<CompanyRegisterScreen> createState() => _CompanyRegisterScreenState();
}

class _CompanyRegisterScreenState extends State<CompanyRegisterScreen> {
  bool _ar = true;
  bool _saving = false;
  bool _done = false;

  final _name = TextEditingController();
  final _address = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _email = TextEditingController();
  final _licenseNo = TextEditingController();
  final _licenseClass = TextEditingController();
  final _licenseDoc = TextEditingController();
  final _taxNo = TextEditingController();
  final _commercialReg = TextEditingController();
  final _insurancePolicy = TextEditingController();
  final _pastTrips = TextEditingController();
  final Set<String> _services = <String>{};
  DateTime? _licenseExpiry;
  DateTime? _insuranceExpiry;

  String _t(String ar, String en) => _ar ? ar : en;

  String _serviceLabel(String id) => switch (id) {
        'transportation' => _t('النقل والمواصلات', 'Transportation'),
        'meals' => _t('الوجبات', 'Meals'),
        'hotel' => _t('الإقامة الفندقية', 'Hotel accommodation'),
        'guide' => _t('مرشد سياحي', 'Tour guide'),
        'tickets' => _t('تذاكر الدخول', 'Entrance tickets'),
        _ => _t('خدمات أخرى', 'Other services'),
      };

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _contact.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    _email.dispose();
    _licenseNo.dispose();
    _licenseClass.dispose();
    _licenseDoc.dispose();
    _taxNo.dispose();
    _commercialReg.dispose();
    _insurancePolicy.dispose();
    _pastTrips.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<DateTime?> _pick(DateTime? current) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 15),
    );
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty ||
        _address.text.trim().isEmpty ||
        _contact.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _licenseNo.text.trim().isEmpty ||
        _licenseClass.text.trim().isEmpty ||
        _taxNo.text.trim().isEmpty ||
        _commercialReg.text.trim().isEmpty ||
        _insurancePolicy.text.trim().isEmpty ||
        _licenseExpiry == null ||
        _insuranceExpiry == null) {
      _msg(_t('من فضلك املأ كل الحقول المطلوبة', 'Please fill in all required fields'));
      return;
    }
    if (_services.isEmpty) {
      _msg(_t('من فضلك اختر خدمة واحدة على الأقل', 'Please select at least one service'));
      return;
    }
    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;
      final ref = db.collection('companies').doc();
      final batch = db.batch();
      batch.set(ref, {
        'companyName': _name.text.trim(),
        'status': 'pending',
        'licenseNumber': _licenseNo.text.trim(),
        'licenseClass': _licenseClass.text.trim(),
        'licenseExpiry': _licenseExpiry!.toIso8601String(),
        'insuranceExpiry': _insuranceExpiry!.toIso8601String(),
        'services': _services.toList(),
        'pastTrips': _pastTrips.text.trim(),
        'formLanguage': _ar ? 'ar' : 'en',
        'createdAt': DateTime.now().toIso8601String(),
      });
      batch.set(ref.collection('private').doc('details'), {
        'contactPerson': _contact.text.trim(),
        'phone': _phone.text.trim(),
        'whatsapp': _whatsapp.text.trim(),
        'email': _email.text.trim(),
        'address': _address.text.trim(),
        'taxNumber': _taxNo.text.trim(),
        'commercialRegistration': _commercialReg.text.trim(),
        'insurancePolicy': _insurancePolicy.text.trim(),
        'licenseDocumentLink': _licenseDoc.text.trim(),
      });
      await batch.commit();
      if (!mounted) return;
      setState(() {
        _saving = false;
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final code = e is FirebaseException ? e.code : 'error';
      _msg('${_t('تعذر إرسال الطلب، حاول مرة أخرى', 'Could not submit, please try again')} ($code)');
    }
  }

  Widget _field(TextEditingController c, String label,
      {TextInputType? type, int maxLines = 1, String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: type,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label, helperText: helper),
      ),
    );
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime> onPicked) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          final d = await _pick(value);
          if (d != null) setState(() => onPicked(d));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(value == null ? '' : _fmt(value)),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_t('تسجيل شركة سياحة', 'Tourism Company Registration')),
        ),
        body: _done ? _doneView() : _formView(),
      ),
    );
  }

  Widget _doneView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 72, color: DSBAColors.success),
            const SizedBox(height: 16),
            Text(
              _t('تم استلام طلب التسجيل', 'Registration received'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                'شكراً لكم. سيقوم مكتب العلاقات العامة بمراجعة بياناتكم والتواصل معكم.',
                'Thank you. The PR office will review your details and contact you.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: DSBAColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('العربية')),
              ButtonSegment(value: false, label: Text('English')),
            ],
            selected: {_ar},
            onSelectionChanged: (s) => setState(() => _ar = s.first),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _t(
            'المدرسة الألمانية سان شارل بورومي بالإسكندرية (DSBA)',
            'Deutsche Schule der Borromäerinnen Alexandria (DSBA)',
          ),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        Text(
          _t(
            'برجاء ملء البيانات التالية لتسجيل شركتكم كمورد لرحلات المدرسة. كل الحقول مطلوبة عدا الحقول المكتوب بجانبها (اختياري).',
            'Please fill in the details below to register your company as a school trip provider. All fields are required except those marked (optional).',
          ),
          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
        ),
        const SizedBox(height: 16),
        _sectionTitle(_t('بيانات الشركة', 'Company information')),
        _field(_name, _t('اسم الشركة الرسمي', 'Official company name')),
        _field(_address, _t('العنوان', 'Address'), maxLines: 2),
        _field(_contact, _t('اسم المسؤول', 'Contact person')),
        _field(_phone, _t('رقم التليفون الرسمي', 'Official phone number'),
            type: TextInputType.phone),
        _field(_whatsapp, _t('رقم الواتساب (اختياري)', 'WhatsApp number (optional)'),
            type: TextInputType.phone),
        _field(_email, _t('البريد الإلكتروني الرسمي', 'Official email'),
            type: TextInputType.emailAddress),
        _sectionTitle(_t('الترخيص والبيانات القانونية', 'License and legal details')),
        _field(_licenseNo, _t('رقم الترخيص السياحي', 'Tourism license number')),
        _field(
          _licenseClass,
          _t('تصنيف الرخصة', 'License classification'),
          helper: _t('مثال: فئة (أ)', 'Example: Category A'),
        ),
        _dateField(_t('تاريخ انتهاء الرخصة', 'License expiry date'), _licenseExpiry,
            (d) => _licenseExpiry = d),
        _field(
          _licenseDoc,
          _t('رابط صورة الرخصة (اختياري)', 'License document link (optional)'),
          type: TextInputType.url,
          helper: _t('مثلاً رابط مشاركة من Google Drive', 'For example a Google Drive share link'),
        ),
        _field(_taxNo, _t('رقم التسجيل الضريبي', 'Tax registration number')),
        _field(_commercialReg, _t('رقم السجل التجاري', 'Commercial registration number')),
        _field(_insurancePolicy, _t('رقم وثيقة التأمين', 'Insurance policy number')),
        _dateField(_t('تاريخ انتهاء التأمين', 'Insurance expiry date'), _insuranceExpiry,
            (d) => _insuranceExpiry = d),
        _sectionTitle(_t('الخدمات السياحية المتاحة', 'Available tourism services')),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: _serviceIds
                .map((id) => FilterChip(
                      label: Text(_serviceLabel(id)),
                      selected: _services.contains(id),
                      onSelected: (v) => setState(() {
                        if (v) {
                          _services.add(id);
                        } else {
                          _services.remove(id);
                        }
                      }),
                    ))
                .toList(),
          ),
        ),
        _field(
          _pastTrips,
          _t('الرحلات السابقة مع المدرسة (اختياري)', 'Past trips with the school (optional)'),
          maxLines: 4,
          helper: _t(
            'هذا الحقل سيظهر لمدرسي المدرسة',
            'This field will be visible to the school teachers',
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_t('إرسال', 'Submit')),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
