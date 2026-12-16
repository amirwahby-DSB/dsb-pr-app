import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final data = MockDataService.instance;
    final user = data.currentUser;
    final requests = data.getMyRequests();
    final announcements = data.getAnnouncements();
    final lang = LocaleService.instance.language;

    final portalTitle = switch (lang) {
      AppLanguage.ar => 'بوابة مكتب العلاقات العامة',
      AppLanguage.en => 'Public Relations Office Portal',
      AppLanguage.de => 'Portal des PR-Büros',
    };
    final schoolName = switch (lang) {
      AppLanguage.ar => 'المدرسة الألمانية سان شارل بورومي بالإسكندرية',
      AppLanguage.en => 'Deutsche Schule der Borromäerinnen Alexandria',
      AppLanguage.de => 'Deutsche Schule der Borromäerinnen Alexandria',
    };

    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white,
            backgroundImage: const AssetImage('assets/branding/dsba_logo.jpg'),
            onBackgroundImageError: (_, __) {}, // graceful fallback if asset missing at build time
          ),
        ),
        title: Text(lang == AppLanguage.ar ? 'بوابة DSBA' : 'DSBA Portal'),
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
            // Branding banner: the portal belongs to DSBA and is run by the PR office
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/branding/dsba_logo.jpg',
                        width: 44,
                        height: 44,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 44, height: 44),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            portalTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: DSBAColors.primaryCrimson,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            schoolName,
                            style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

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
                          Text(user.role.id,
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

            // Open requests carousel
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
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: requests.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) => _RequestMiniCard(request: requests[i]),
              ),
            ),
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
                Text(request.pillar.titleAr,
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
