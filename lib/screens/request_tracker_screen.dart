import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';
import 'request_tracker_strings.dart';

/// نصوص إضافية (AR/EN/DE) للمتابعة وسجل الإجراءات
class _ExtraStrings {
  static AppLanguage get _lang => LocaleService.instance.language;

  static String get teacher => switch (_lang) {
        AppLanguage.ar => 'المدرس',
        AppLanguage.en => 'Teacher',
        AppLanguage.de => 'Lehrkraft',
      };

  static String get changeStatus => switch (_lang) {
        AppLanguage.ar => 'تغيير حالة الطلب',
        AppLanguage.en => 'Change request status',
        AppLanguage.de => 'Status ändern',
      };

  static String get timeTaken => switch (_lang) {
        AppLanguage.ar => 'الوقت المستغرق للإنجاز',
        AppLanguage.en => 'Time taken to complete',
        AppLanguage.de => 'Bearbeitungsdauer',
      };

  static String get actionsLog => switch (_lang) {
        AppLanguage.ar => 'سجل الإجراءات',
        AppLanguage.en => 'Actions log',
        AppLanguage.de => 'Maßnahmenprotokoll',
      };

  static String get addAction => switch (_lang) {
        AppLanguage.ar => 'إضافة إجراء',
        AppLanguage.en => 'Add action',
        AppLanguage.de => 'Maßnahme hinzufügen',
      };

  static String get noActions => switch (_lang) {
        AppLanguage.ar => 'لا توجد إجراءات مسجلة بعد',
        AppLanguage.en => 'No actions logged yet',
        AppLanguage.de => 'Noch keine Maßnahmen erfasst',
      };

  static String get actionType => switch (_lang) {
        AppLanguage.ar => 'نوع الإجراء',
        AppLanguage.en => 'Action type',
        AppLanguage.de => 'Art der Maßnahme',
      };

  static String get note => switch (_lang) {
        AppLanguage.ar => 'ملاحظة',
        AppLanguage.en => 'Note',
        AppLanguage.de => 'Notiz',
      };

  static String get save => switch (_lang) {
        AppLanguage.ar => 'حفظ',
        AppLanguage.en => 'Save',
        AppLanguage.de => 'Speichern',
      };

  static String get cancel => switch (_lang) {
        AppLanguage.ar => 'إلغاء',
        AppLanguage.en => 'Cancel',
        AppLanguage.de => 'Abbrechen',
      };

  static String get saveError => switch (_lang) {
        AppLanguage.ar => 'تعذر الحفظ، حاول مرة أخرى',
        AppLanguage.en => 'Could not save, please try again',
        AppLanguage.de => 'Speichern fehlgeschlagen, bitte erneut versuchen',
      };

  static String actionLabel(String type) {
    switch (type) {
      case 'letter':
        return switch (_lang) {
          AppLanguage.ar => 'خطاب',
          AppLanguage.en => 'Letter',
          AppLanguage.de => 'Brief',
        };
      case 'phone':
        return switch (_lang) {
          AppLanguage.ar => 'مكالمة هاتفية',
          AppLanguage.en => 'Phone call',
          AppLanguage.de => 'Telefonat',
        };
      case 'email':
        return switch (_lang) {
          AppLanguage.ar => 'بريد إلكتروني',
          AppLanguage.en => 'Email',
          AppLanguage.de => 'E-Mail',
        };
      case 'meeting':
        return switch (_lang) {
          AppLanguage.ar => 'اجتماع',
          AppLanguage.en => 'Meeting',
          AppLanguage.de => 'Besprechung',
        };
      default:
        return switch (_lang) {
          AppLanguage.ar => 'أخرى',
          AppLanguage.en => 'Other',
          AppLanguage.de => 'Sonstiges',
        };
    }
  }

  static String durationText(Duration d) {
    final days = switch (_lang) {
      AppLanguage.ar => 'يوم',
      AppLanguage.en => 'day(s)',
      AppLanguage.de => 'Tag(e)',
    };
    final hours = switch (_lang) {
      AppLanguage.ar => 'ساعة',
      AppLanguage.en => 'hour(s)',
      AppLanguage.de => 'Std.',
    };
    final minutes = switch (_lang) {
      AppLanguage.ar => 'دقيقة',
      AppLanguage.en => 'minute(s)',
      AppLanguage.de => 'Min.',
    };
    if (d.inDays >= 1) return '${d.inDays} $days';
    if (d.inHours >= 1) return '${d.inHours} $hours';
    final m = d.inMinutes < 1 ? 1 : d.inMinutes;
    return '$m $minutes';
  }
}

const _actionTypes = ['letter', 'phone', 'email', 'meeting', 'other'];

IconData _actionIcon(String type) {
  switch (type) {
    case 'letter':
      return Icons.description_outlined;
    case 'phone':
      return Icons.phone_outlined;
    case 'email':
      return Icons.email_outlined;
    case 'meeting':
      return Icons.groups_outlined;
    default:
      return Icons.more_horiz;
  }
}

class RequestTrackerScreen extends StatefulWidget {
  final PRRequest request;
  const RequestTrackerScreen({super.key, required this.request});

  @override
  State<RequestTrackerScreen> createState() => _RequestTrackerScreenState();
}

class _RequestTrackerScreenState extends State<RequestTrackerScreen> {
  static const _stages = [
    RequestStatus.pending,
    RequestStatus.inProgress,
    RequestStatus.completed,
  ];

  DocumentReference<Map<String, dynamic>> get _doc => FirebaseFirestore.instance
      .collection('requests')
      .doc(widget.request.requestId);

  PRRequest _current(DocumentSnapshot<Map<String, dynamic>>? snap) {
    final data = snap?.data();
    if (data == null) return widget.request;
    try {
      return PRRequest.fromJson(data);
    } catch (_) {
      return widget.request;
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_ExtraStrings.saveError)));
  }

  Future<void> _setStatus(RequestStatus s) async {
    try {
      await _doc.update({
        'status': s.id,
        'completedAt': s == RequestStatus.completed
            ? DateTime.now().toIso8601String()
            : FieldValue.delete(),
      });
    } catch (_) {
      _showError();
    }
  }

  Future<void> _addAction() async {
    final noteController = TextEditingController();
    String type = 'letter';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(_ExtraStrings.addAction),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: InputDecoration(labelText: _ExtraStrings.actionType),
                items: _actionTypes
                    .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(_ExtraStrings.actionLabel(t)),
                        ))
                    .toList(),
                onChanged: (v) => setLocal(() => type = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 3,
                decoration: InputDecoration(labelText: _ExtraStrings.note),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_ExtraStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_ExtraStrings.save),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _doc.collection('actions').add({
        'type': type,
        'note': noteController.text.trim(),
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      _showError();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _doc.snapshots(),
      builder: (context, snap) {
        final request = _current(snap.data);
        final currentIndex =
            _stages.indexOf(request.status).clamp(0, _stages.length - 1);
        final teacher = request.requesterName;

        return Scaffold(
          appBar: AppBar(title: Text(request.requestId)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request.pillar.title,
                          style: const TextStyle(
                              color: DSBAColors.textMuted, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(request.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      if (teacher != null && teacher.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.person_outline,
                                size: 16, color: DSBAColors.textMuted),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${_ExtraStrings.teacher}: $teacher',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(request.description,
                          style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(RequestTrackerStrings.requestStatus,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 16),
              Row(
                children: List.generate(_stages.length, (i) {
                  final done = i <= currentIndex;
                  final isLast = i == _stages.length - 1;
                  return Expanded(
                    child: Row(
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: done
                                    ? statusColor(_stages[i].id)
                                    : const Color(0xFFE0E0E0),
                                shape: BoxShape.circle,
                              ),
                              child: done
                                  ? const Icon(Icons.check,
                                      size: 15, color: Colors.white)
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(_stages[i].label,
                                style: const TextStyle(fontSize: 10)),
                          ],
                        ),
                        if (!isLast)
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i < currentIndex
                                  ? DSBAColors.primaryCrimson
                                  : const Color(0xFFE0E0E0),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              Text(_ExtraStrings.changeStatus,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: RequestStatus.values
                    .map((s) => ChoiceChip(
                          label: Text(s.label),
                          selected: request.status == s,
                          onSelected: (_) => _setStatus(s),
                        ))
                    .toList(),
              ),
              if (request.completedAt != null) ...[
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.timer_outlined,
                        color: DSBAColors.primaryCrimson),
                    title: Text(_ExtraStrings.timeTaken),
                    subtitle: Text(_ExtraStrings.durationText(
                        request.completedAt!.difference(request.createdAt))),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_ExtraStrings.actionsLog,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  TextButton.icon(
                    onPressed: _addAction,
                    icon: const Icon(Icons.add),
                    label: Text(_ExtraStrings.addAction),
                  ),
                ],
              ),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _doc
                    .collection('actions')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, actionsSnap) {
                  final docs = actionsSnap.data?.docs ?? [];
                  if (docs.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _ExtraStrings.noActions,
                        style: const TextStyle(color: DSBAColors.textMuted),
                      ),
                    );
                  }
                  return Column(
                    children: docs.map((d) {
                      final data = d.data();
                      final type = (data['type'] as String?) ?? 'other';
                      final note = (data['note'] as String?) ?? '';
                      final created = ((data['createdAt'] as String?) ?? '')
                          .replaceFirst('T', ' ');
                      final shortDate =
                          created.length >= 16 ? created.substring(0, 16) : created;
                      return Card(
                        child: ListTile(
                          leading: Icon(_actionIcon(type),
                              color: DSBAColors.primaryCrimson),
                          title: Text(_ExtraStrings.actionLabel(type)),
                          subtitle: Text(
                              note.isEmpty ? shortDate : '$note\n$shortDate'),
                          isThreeLine: note.isNotEmpty,
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(RequestTrackerStrings.timeline,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_outline,
                      color: DSBAColors.primaryCrimson),
                  title: Text(RequestTrackerStrings.prOfficerName),
                  subtitle: Text(RequestTrackerStrings.lastUpdated(
                      request.createdAt.toString().split('.').first)),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ChatScreen(threadId: request.requestId)),
                ),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(RequestTrackerStrings.openChat),
              ),
            ],
          ),
        );
      },
    );
  }
}
