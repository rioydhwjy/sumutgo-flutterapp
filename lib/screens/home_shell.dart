import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/sumutgo_theme.dart';
import '../widgets/admin_portal_sheet.dart';
import '../widgets/auth_modal.dart';
import '../widgets/blur_gate_box.dart';
import '../widgets/compare_sheet.dart';
import '../widgets/my_bookings_sheet.dart';
import '../widgets/server_settings_dialog.dart';
import 'analytics_tab.dart';
import 'directory_tab.dart';
import 'map_tab.dart';
import 'planner_tab.dart';

class HomeShell extends StatelessWidget {
  final SumutGoState appState;

  const HomeShell({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 960;
    final authed = appState.isAuthenticated;
    final user = appState.currentUser;

    final bookingsLabel = user == null
        ? 'Booking Saya'
        : user.isGuide
            ? 'Jadwal Tur'
            : user.isAdmin
                ? 'Semua Booking'
                : 'Booking Saya';

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: isWide ? 68 : 60,
        shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        titleSpacing: isWide ? 14 : 10,
        title: Row(
          children: [
            // Brand Logo
            Flexible(
              child: InkWell(
                onTap: () => appState.switchTab(0),
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: isWide ? 36 : 32,
                      height: isWide ? 36 : 32,
                      decoration: BoxDecoration(
                        color: SumutColors.lokale,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: SumutColors.lokale.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(Icons.location_on_rounded, color: Colors.white, size: isWide ? 20 : 18),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: isWide ? 20 : 17.5,
                                fontWeight: FontWeight.w800,
                                color: SumutColors.lokale,
                              ),
                              children: const [
                                TextSpan(text: 'Sumut'),
                                TextSpan(text: 'GO', style: TextStyle(color: SumutColors.ink)),
                              ],
                            ),
                          ),
                          if (width >= 380)
                            const Text(
                              'MEDAN TOUR GUIDE',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 8,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                                color: SumutColors.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isWide) ...[
              const SizedBox(width: 24),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: SumutColors.lokaleSoft.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: SumutColors.lokaleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TopNavPill('Beranda & Pemandu', 0, appState.activeTabIndex == 0, appState.switchTab),
                    _TopNavPill('Peta Basecamp', 1, appState.activeTabIndex == 1, appState.switchTab),
                    _TopNavPill('Kalkulator Trip', 2, appState.activeTabIndex == 2, appState.switchTab),
                    _TopNavPill('Destinasi & Mitra', 3, appState.activeTabIndex == 3, appState.switchTab),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          // Compare Button
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: () => showCompareSheet(context, appState),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: SumutColors.lokaleSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: SumutColors.lokaleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (width >= 520) ...[
                      const Text('Bandingkan', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SumutColors.lokale)),
                      const SizedBox(width: 5),
                    ] else
                      const Icon(Icons.compare_arrows_rounded, size: 15, color: SumutColors.lokale),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: SumutColors.lokale, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        '${appState.compareList.length}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Favorite Toggle
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: appState.toggleOnlyFavorites,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: appState.onlyFavorites ? const Color(0xFFF43F5E) : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: appState.onlyFavorites ? const Color(0xFFF43F5E) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.favorite_rounded,
                      size: 14,
                      color: appState.onlyFavorites ? Colors.white : const Color(0xFFF43F5E),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${appState.favorites.length}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: appState.onlyFavorites ? Colors.white : SumutColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Server Settings Icon
          IconButton(
            tooltip: 'Pengaturan Server API',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            onPressed: () => showServerSettingsDialog(context, appState),
            icon: Icon(
              !appState.isOfflineFallback
                  ? Icons.cloud_done_outlined
                  : (appState.isServerReachable && appState.requiresAuthForSync)
                      ? Icons.cloud_queue_rounded
                      : Icons.cloud_off_rounded,
              size: 19,
              color: !appState.isOfflineFallback
                  ? SumutColors.lokale
                  : (appState.isServerReachable && appState.requiresAuthForSync)
                      ? SumutColors.lokale
                      : SumutColors.amberText,
            ),
          ),
          // Auth Controls
          if (!authed) ...[
            if (width >= 440)
              TextButton(
                onPressed: () => showAuthModal(context, appState, initialMode: 'login'),
                child: const Text('Masuk', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SumutColors.lokale)),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ElevatedButton(
                onPressed: () => showAuthModal(
                  context,
                  appState,
                  initialMode: width >= 440 ? 'register' : 'login',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  minimumSize: const Size(0, 32),
                ),
                child: Text(width >= 440 ? 'Daftar' : 'Masuk', style: const TextStyle(fontSize: 11.5)),
              ),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: PopupMenuButton<String>(
                tooltip: 'Menu Akun',
                onSelected: (val) async {
                  if (val == 'bookings') {
                    await showMyBookingsSheet(context, appState);
                  } else if (val == 'admin') {
                    await showAdminPortalSheet(context, appState);
                  } else if (val == 'logout') {
                    await appState.logout();
                    if (context.mounted) {
                      showSumutToast(context, 'Anda berhasil keluar. Detail sensitif pemandu dikunci kembali.', tone: 'info');
                    }
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    enabled: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w800, color: SumutColors.ink, fontSize: 13)),
                        Text('${user.email} • ${user.role.toUpperCase()}', style: const TextStyle(fontSize: 11, color: SumutColors.muted)),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'bookings',
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_month_rounded, size: 17, color: SumutColors.lokale),
                        const SizedBox(width: 8),
                        Text(bookingsLabel, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  if (user.isAdmin)
                    const PopupMenuItem(
                      value: 'admin',
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_outlined, size: 17, color: SumutColors.amberText),
                          SizedBox(width: 8),
                          Text('Portal Admin & Konfirmasi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout_rounded, size: 17, color: SumutColors.roseText),
                        SizedBox(width: 8),
                        Text('Keluar', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SumutColors.roseText)),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: SumutColors.lokaleBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: SumutColors.lokale,
                        child: Text(
                          user!.initials,
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                      if (width >= 560) ...[
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 95),
                          child: Text(
                            user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SumutColors.ink),
                          ),
                        ),
                      ],
                      const SizedBox(width: 2),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: SumutColors.muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (appState.isOfflineFallback)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              color: (appState.isServerReachable && appState.requiresAuthForSync && !appState.isDemoOfflineSession)
                  ? SumutColors.lokaleSoft
                  : SumutColors.amberBg,
              child: Row(
                children: [
                  Icon(
                    (appState.isServerReachable && appState.requiresAuthForSync && !appState.isDemoOfflineSession)
                        ? Icons.cloud_done_outlined
                        : Icons.info_outline_rounded,
                    size: 15,
                    color: (appState.isServerReachable && appState.requiresAuthForSync && !appState.isDemoOfflineSession)
                        ? SumutColors.lokale
                        : SumutColors.amberText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      appState.isDemoOfflineSession
                          ? 'Mode Demo Offline aktif • Menampilkan 150 pemandu lokal dari dataset seed.'
                          : (appState.isServerReachable && appState.requiresAuthForSync)
                              ? 'Server API (${appState.apiBaseUrl}) terhubung • Menampilkan katalog seed lokal. Masuk untuk memuat data live.'
                              : 'Server API (${appState.apiBaseUrl}) belum terhubung • Menampilkan katalog seed lokal.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: (appState.isServerReachable && appState.requiresAuthForSync && !appState.isDemoOfflineSession)
                            ? SumutColors.lokale
                            : SumutColors.amberText,
                      ),
                    ),
                  ),
                  if (appState.isServerReachable && appState.requiresAuthForSync && !appState.isDemoOfflineSession)
                    TextButton(
                      onPressed: () => showAuthModal(context, appState, initialMode: 'login'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('Masuk', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  TextButton(
                    onPressed: () => showServerSettingsDialog(context, appState),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Atur Server', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: appState.activeTabIndex,
              children: [
                DirectoryTab(appState: appState),
                MapTab(appState: appState),
                PlannerTab(appState: appState),
                AnalyticsTab(appState: appState),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: appState.activeTabIndex,
              onDestinationSelected: appState.switchTab,
              backgroundColor: Colors.white,
              indicatorColor: SumutColors.lokaleSoft,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded, color: SumutColors.lokale),
                  label: 'Pemandu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map_rounded, color: SumutColors.lokale),
                  label: 'Peta',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calculate_outlined),
                  selectedIcon: Icon(Icons.calculate_rounded, color: SumutColors.lokale),
                  label: 'Kalkulator',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_outlined),
                  selectedIcon: Icon(Icons.insights_rounded, color: SumutColors.lokale),
                  label: 'Mitra',
                ),
              ],
            ),
    );
  }
}

class _TopNavPill extends StatelessWidget {
  final String label;
  final int idx;
  final bool active;
  final ValueChanged<int> onTap;

  const _TopNavPill(this.label, this.idx, this.active, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap(idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? SumutColors.lokale : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : SumutColors.ink,
          ),
        ),
      ),
    );
  }
}
