import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dashboard_strings.dart';
import '../models/pr_request.dart';
import '../models/app_user.dart';
import '../services/mock_data_service.dart';
import '../services/app_strings.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';
import '../widgets/status_pill.dart';
import 'request_form_screen.dart';
import 'request_tracker_screen.dart';
import 'requests_list_screen.dart';
import 'services_catalog_screen.dart';
import 'chat_screen.dart';
import 'announcements_screen.dart';
import 'announcements_strings.dart';
import 'tourism_companies_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  String _roleLabel(UserRole role, AppLanguage lang) => switch (role) {
        UserRole.faculty => switch (lang) {
            AppLanguage.ar => 'هيئة تدريس',
            AppLanguage.en => 'Faculty',
            AppLanguage.de => 'Lehrkraft',
          },
        UserRole.staff => switch (lang) {
            AppLanguage.ar => 'موظف',
            AppLanguage.en => 'Staff',
            AppLanguage.de => 'Mitarbeiter',
          },
        UserRole.prStaff => switch (lang) {
            AppLanguage.ar => 'موظف علاقات عامة',
            AppLanguage.en => 'PR Staff',
            AppLanguage.de => 'PR-Mitarbeiter',
          },
        UserRole.prAdmin => switch (lang) {
            AppLanguage.ar => 'إدارة العلاقات العامة',
            AppLanguage.en => 'PR Admin',
            AppLanguage.de => 'PR-Leitung',
          },
        UserRole.leadership => switch (lang) {
            AppLanguage.ar => 'قيادة عليا',
            AppLanguage.en => 'Leadership',
            AppLanguage.de => 'Schulleitung',
          },
      };

  @override
  Widget build(BuildContext context) {
    final data = MockDataService.instance;
    final user = data.currentUser;
    final announcements = data.getAnnouncements();
    final lang = LocaleService.instance.language;

    // موظفو العلاقات العامة يشوفوا كل الطلبات، والباقي طلباتهم هم فقط
    final requestsRef = FirebaseFirestore.instance.collection('requests');
    final Query<Map<String, dynamic>> requestsQuery = user.role.canManageRequests
        ? requestsRef
        : requestsRef.where('ownerCode', isEqualTo: user.userId);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        title: Text(AppStrings.home),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {},
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Greeting header
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: DSBAColors.accentGold,
                      child: Icon(Icons.person, color: DSBAColors.neutralDark),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${AppStrings.welcome} ${lang == AppLanguage.ar ? user.fullNameAr : user.fullName}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          Text(_roleLabel(user.role, lang),
                              style: const TextStyle(color: DSBAColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Quick actions grid
            Text(AppStrings.quickActions,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // Fixed height instead of aspect ratio — these rows only
                // hold an icon + one line of text, so a tall ratio-based
                // height (especially on wide/web screens) left a lot of
                // empty space below the content.
                mainAxisExtent: 60,
              ),
              children: [
                _QuickAction(
                  icon: Icons.add_circle_outline,
                  label: AppStrings.newRequest,
                  accentColor: DSBAColors.accentGold,
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const RequestFormScreen())),
                ),
                _QuickAction(
                  icon: Icons.track_changes_outlined,
                  label: AppStrings.trackRequests,
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const RequestsListScreen())),
                ),
                _QuickAction(
                  icon: Icons.travel_explore_outlined,
                  label: lang == AppLanguage.ar
                      ? 'بوابة الرحلات'
                      : lang == AppLanguage.en
                          ? 'Trips Portal'
                          : 'Reiseportal',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const TourismCompaniesScreen())),
                ),
                _QuickAction(
                  icon: Icons.menu_book_outlined,
                  label: AppStrings.serviceGuide,
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ServicesCatalogScreen())),
                ),
                _QuickAction(
                  icon: Icons.chat_bubble_outline,
                  label: AppStrings.officeChat,
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ChatScreen(threadId: 'general_pr_office'))),
                ),
                _QuickAction(
                  icon: Icons.campaign_outlined,
                  label: AppStrings.departmentAnnouncements,
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AnnouncementsScreen())),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Open requests carousel (real data from Firestore)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppStrings.currentRequests,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                GestureDetector(
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const RequestsListScreen())),
                  child: Text(AppStrings.viewAll,
                      style: const TextStyle(color: DSBAColors.primaryCrimson, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _OpenRequestsStrip(query: requestsQuery),
            const SizedBox(height: 20),

            // Announcements feed — shows the most recent announcement,
            // tap to open the full Department Announcements screen.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppStrings.latestAnnouncements,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AnnouncementsScreen())),
                  child: Text(AppStrings.viewAll,
                      style: const TextStyle(color: DSBAColors.primaryCrimson, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (announcements.isEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.campaign_outlined, color: DSBAColors.primaryCrimson),
                  title: Text(AnnouncementsStrings.emptyState),
                ),
              )
            else
              Card(
                child: InkWell(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AnnouncementsScreen())),
                  child: ListTile(
                    leading: const Icon(Icons.campaign_outlined, color: DSBAColors.primaryCrimson),
                    title: Text(announcements.first.title),
                    subtitle: Text(
                      announcements.first.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// شريط "طلباتي الحالية": الطلبات المفتوحة الحقيقية من Firestore.
class _OpenRequestsStrip extends StatelessWidget {
  final Query<Map<String, dynamic>> query;
  const _OpenRequestsStrip({required this.query});

  static bool _isOpen(RequestStatus s) =>
      s == RequestStatus.pending ||
      s == RequestStatus.inProgress ||
      s == RequestStatus.awaitingInfo;

  @override
  Widget build(BuildContext context) {
    final lang = LocaleService.instance.language;
    String s(String ar, String en, String de) => switch (lang) {
          AppLanguage.ar => ar,
          AppLanguage.en => en,
          AppLanguage.de => de,
        };

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline, color: DSBAColors.textMuted),
              title: Text(
                s('تعذر تحميل الطلبات', 'Could not load requests',
                    'Anträge konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const SizedBox(
            height: 130,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final list = <PRRequest>[];
        for (final doc in snap.data!.docs) {
          try {
            final r = PRRequest.fromJson(doc.data());
            if (_isOpen(r.status)) list.add(r);
          } catch (_) {
            // تجاهل أي مستند بيانات غير صالحة
          }
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final items = list.take(10).toList();
        if (items.isEmpty) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.assignment_outlined, color: DSBAColors.primaryCrimson),
              title: Text(
                s('لا توجد طلبات حالية', 'No current requests', 'Keine aktuellen Anträge'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            ),
          );
        }
        return SizedBox(
          height: 130,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _RequestMiniCard(request: items[i]),
          ),
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  // Optional accent color so specific actions (e.g. "New Request") can
  // stand out with the gold brand color instead of every action looking
  // identically crimson. Defaults to crimson for all other actions.
  final Color accentColor;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accentColor = DSBAColors.primaryCrimson,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      // Explicitly white so every Quick Action card matches — no card
      // should look unintentionally grey/different from the rest.
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: accentColor == DSBAColors.accentGold ? 0.22 : 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                // Gold is too pale to read as an icon color on white, so for
                // the gold accent we keep the icon dark and let the tinted
                // gold background carry the color instead (same idea as the
                // gold avatar + dark icon used in the greeting card above).
                child: Icon(
                  icon,
                  color: accentColor == DSBAColors.accentGold ? DSBAColors.neutralDark : accentColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestMiniCard extends StatelessWidget {
  final PRRequest request;
  const _RequestMiniCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RequestTrackerScreen(request: request)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(request.pillar.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted)),
                const SizedBox(height: 6),
                Text(
                  request.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const Spacer(),
                StatusPill(status: request.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
