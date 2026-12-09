import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/features/home/screens/home_screen.dart';
import 'package:styleai/features/home/screens/calendar_screen.dart';
import 'package:styleai/features/wardrobe/screens/wardrobe_screen.dart';
import 'package:styleai/features/try_on/screens/try_on_screen.dart';
import 'package:styleai/features/recommendation/screens/discover_screen.dart';
import 'package:styleai/features/profile/screens/profile_screen.dart';
import 'package:styleai/providers/app_state_provider.dart';

/// StyleAI — Main Layout
/// Bottom nav with 6 tabs: Home, Calendar, Wardrobe, Try-On, Discover, Profile.

class MainLayout extends StatefulWidget {
  const MainLayout({super.key, this.initialIndex = 0});

  /// Which tab to start on (0 = Home)
  final int initialIndex;

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late AnimationController _navAnimController;

  // ── 6 Tab screens ──
  static const List<Widget> _screens = [
    HomeScreen(),
    CalendarScreen(),     // ← index 1
    WardrobeScreen(),     // ← index 2
    TryOnScreen(),        // ← index 3
    DiscoverScreen(),     // ← index 4
    ProfileScreen(),      // ← index 5
  ];

  // ── 6 Nav items ──
  static const List<_NavItem> _navItems = [
    _NavItem(
      label:      AppStrings.navHome,
      icon:       Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    _NavItem(
      label:      AppStrings.navCalendar,
      icon:       Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month_rounded,
    ),
    _NavItem(
      label:      AppStrings.navWardrobe,
      icon:       Icons.checkroom_outlined,
      activeIcon: Icons.checkroom_rounded,
    ),
    _NavItem(
      label:      AppStrings.navTryOn,
      icon:       Icons.accessibility_new_outlined,
      activeIcon: Icons.accessibility_new_rounded,
    ),
    _NavItem(
      label:      AppStrings.navDiscover,
      icon:       Icons.explore_outlined,
      activeIcon: Icons.explore_rounded,
    ),
    _NavItem(
      label:      AppStrings.navProfile,
      icon:       Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _navAnimController = AnimationController(
      vsync:    this,
      duration: AppDurations.fast,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // React to programmatic tab switches (e.g. "Try On" button in Discover)
    final requested = context.watch<AppStateProvider>().selectedTabIndex;
    if (requested != _currentIndex) {
      setState(() => _currentIndex = requested);
      _navAnimController
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _navAnimController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (index == _currentIndex) return;
    context.read<AppStateProvider>().switchToTab(index);
    setState(() => _currentIndex = index);
    _navAnimController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Scaffold(
      body: IndexedStack(
        index:    _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: _buildNavBar(isDark),
    );
  }

  Widget _buildNavBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkNavBar : AppColors.lightNavBar,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(isDark ? 0.3 : 0.08),
            blurRadius: 16,
            offset:     const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppSizes.navBarHeight,
          child: Row(
            children: List.generate(
              _navItems.length,
              (index) => Expanded(
                child: _NavBarItem(
                  item:     _navItems[index],
                  isActive: _currentIndex == index,
                  isDark:   isDark,
                  onTap:    () => _onTabTapped(index),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 🔵 NAV BAR ITEM
// ─────────────────────────────────────────────
class _NavBarItem extends StatefulWidget {
  const _NavBarItem({
    required this.item,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });
  final _NavItem item; final bool isActive, isDark; final VoidCallback onTap;

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double>   _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppDurations.fast);
    _scaleAnim  = Tween<double>(begin: 1.0, end: 0.85).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  void _handleTap() {
    _controller.forward().then((_) => _controller.reverse());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor   = widget.isDark
        ? AppColors.darkNavBarActive   : AppColors.lightNavBarActive;
    final inactiveColor = widget.isDark
        ? AppColors.darkNavBarInactive : AppColors.lightNavBarInactive;
    final color         = widget.isActive ? activeColor : inactiveColor;

    return GestureDetector(
      onTap:    _handleTap,
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize:      MainAxisSize.min,
            children: [
              // Active dot
              AnimatedContainer(
                duration: AppDurations.normal,
                width:  widget.isActive ? 20 : 0,
                height: 3,
                margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                decoration: BoxDecoration(
                  color:        widget.isActive ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
              // Icon
              AnimatedSwitcher(
                duration: AppDurations.fast,
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.isActive ? widget.item.activeIcon : widget.item.icon,
                  key:   ValueKey(widget.isActive),
                  color: color,
                  size:  22,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              // Label
              AnimatedDefaultTextStyle(
                duration: AppDurations.fast,
                style: AppTextStyles.dark.navLabel.copyWith(
                  color:      color,
                  fontWeight: widget.isActive ? FontWeight.w600 : FontWeight.w400,
                  fontSize:   11,
                ),
                child: Text(widget.item.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 📦 NAV ITEM MODEL
// ─────────────────────────────────────────────
class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
  final String label; final IconData icon, activeIcon;
}