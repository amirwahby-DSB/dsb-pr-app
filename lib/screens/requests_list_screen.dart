import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../models/pr_request.dart';
import '../models/app_user.dart';
import '../theme/app_theme.dart';
import '../widgets/status_pill.dart';
import 'request_form_screen.dart';
import 'request_tracker_screen.dart';

/// Module B — full ticket list with Active | Completed | All tabs,
/// referenced from the bottom nav tab. Reads live from Firestore.
/// موظفو العلاقات العامة يشوفوا كل الطلبات، وباقي المستخدمين طلباتهم فقط.
class RequestsListScreen extends StatefulWidget {
  const RequestsListScreen({super.key});

  @override
  State<RequestsListScreen> createState() => _RequestsListScreenState();
}

class _RequestsListScreenState extends State<RequestsListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<PRRequest> _filtered(List<PRRequest> all, int tabIndex) {
    switch (tabIndex) {
      case 0: // Active
        return all
            .where((r) =>
                r.status == RequestStatus.pending ||
                r.status == RequestStatus.inProgress ||
                r.status == RequestStatus.awaitingInfo)
            .toList();
      case 1: // Completed
        return all.where((r) => r.status == RequestStatus.completed).toList();
      default: // All
        return all;
    }
  }

  List<PRRequest> _parse(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final list = <PRRequest>[];
    for (final doc in snapshot.docs) {
      try {
        list.add(PRRequest.fromJson(doc.data()));
      } catch (_) {
        // تجاهل أي مستند بيانات غير صالح بدل ما الشاشة كلها تقع
      }
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final me = MockDataService.instance.currentUser;
    final seesAll = me.role.canManageRequests;
    final ref = FirebaseFirestore.instance.collection('requests');
    final Query<Map<String, dynamic>> query =
        seesAll ? ref : ref.where('ownerCode', isEqualTo: me.userId);

    return Scaffold(
      appBar: AppBar(
        title: Text(seesAll ? _Strings.allRequestsTitle : _Strings.myRequestsTitle),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: _Strings.tabActive),
            Tab(text: _Strings.tabCompleted),
            Tab(text: _Strings.tabAll),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RequestFormScreen()),
        ),
        backgroundColor: DSBAColors.primaryCrimson,
        icon: const Icon(Icons.add),
        label: Text(_Strings.newRequest),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _Strings.loadError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: DSBAColors.textMuted),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = _parse(snapshot.data!);
          return TabBarView(
            controller: _tabController,
            children: List.generate(3, (tabIndex) {
              final items = _filtered(all, tabIndex);
              if (items.isEmpty) {
                return Center(
                  child: Text(
                    _Strings.noRequestsHere,
                    style: const TextStyle(color: DSBAColors.textMuted),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _RequestListTile(request: items[i]),
              );
            }),
          );
        },
      ),
    );
  }
}

class _RequestListTile extends StatelessWidget {
  final PRRequest request;
  const _RequestListTile({required this.request});

  @override
  Widget build(BuildContext context) {
    final teacher = request.requesterName;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RequestTrackerScreen(request: request)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(request.requestId,
                      style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted)),
                  StatusPill(status: request.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(request.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 4),
              Text(request.pillar.title,
                  style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted)),
              if (teacher != null && teacher.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 14, color: DSBAColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${_Strings.teacher}: $teacher',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 13, color: DSBAColors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    '${_Strings.createdOn}: ${request.createdAt.toString().split(' ').first}',
                    style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Strings {
  static AppLanguage get _lang => LocaleService.instance.language;

  static String get myRequestsTitle => switch (_lang) {
        AppLanguage.ar => 'طلباتي',
        AppLanguage.en => 'My Requests',
        AppLanguage.de => 'Meine Anträge',
      };

  static String get allRequestsTitle => switch (_lang) {
        AppLanguage.ar => 'كل الطلبات',
        AppLanguage.en => 'All Requests',
        AppLanguage.de => 'Alle Anträge',
      };

  static String get tabActive => switch (_lang) {
        AppLanguage.ar => 'مفتوحة',
        AppLanguage.en => 'Active',
        AppLanguage.de => 'Aktiv',
      };

  static String get tabCompleted => switch (_lang) {
        AppLanguage.ar => 'مكتملة',
        AppLanguage.en => 'Completed',
        AppLanguage.de => 'Abgeschlossen',
      };

  static String get tabAll => switch (_lang) {
        AppLanguage.ar => 'الكل',
        AppLanguage.en => 'All',
        AppLanguage.de => 'Alle',
      };

  static String get noRequestsHere => switch (_lang) {
        AppLanguage.ar => 'لا توجد طلبات هنا حالياً',
        AppLanguage.en => 'No requests here yet',
        AppLanguage.de => 'Derzeit keine Anträge',
      };

  static String get createdOn => switch (_lang) {
        AppLanguage.ar => 'أُنشئ',
        AppLanguage.en => 'Created',
        AppLanguage.de => 'Erstellt',
      };

  static String get newRequest => switch (_lang) {
        AppLanguage.ar => 'طلب جديد',
        AppLanguage.en => 'New Request',
        AppLanguage.de => 'Neuer Antrag',
      };

  static String get teacher => switch (_lang) {
        AppLanguage.ar => 'المدرس',
        AppLanguage.en => 'Teacher',
        AppLanguage.de => 'Lehrkraft',
      };

  static String get loadError => switch (_lang) {
        AppLanguage.ar => 'تعذر تحميل الطلبات، تأكد من الاتصال وحاول مرة أخرى',
        AppLanguage.en => 'Could not load requests, check your connection and try again',
        AppLanguage.de => 'Anträge konnten nicht geladen werden, bitte Verbindung prüfen',
      };
}
