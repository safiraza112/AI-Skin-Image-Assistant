import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'scan_screen.dart';

/// 5-tab shell: Home | Library | (Scan FAB) | History | Profile.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return PopScope(
          canPop: app.tab == AppState.tabHome,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) app.goTab(AppState.tabHome);
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: app.tab,
                children: const [
                  HomeScreen(),
                  LibraryScreen(),
                  ScanScreen(),
                  HistoryScreen(),
                  ProfileScreen(),
                ],
              ),
            ),
            floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
            floatingActionButton: _ScanFab(onTap: () => app.goTab(AppState.tabScan)),
            bottomNavigationBar: _BottomBar(current: app.tab, onSelect: app.goTab),
          ),
        );
      },
    );
  }
}

class _ScanFab extends StatelessWidget {
  final VoidCallback onTap;
  const _ScanFab({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [AppColors.teal600, AppColors.emerald500],
          ),
          border: Border.all(color: AppColors.background, width: 4),
          boxShadow: [BoxShadow(color: AppColors.teal600.op(0.35), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int current;
  final ValueChanged<int> onSelect;
  const _BottomBar({required this.current, required this.onSelect});

  Widget _item(IconData icon, String label, int index) {
    final active = current == index;
    final color = active ? AppColors.teal600 : AppColors.slate400;
    return Expanded(
      child: InkWell(
        onTap: () => onSelect(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: AppText.body(size: 10, weight: active ? FontWeight.w700 : FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppColors.slate200)),
        boxShadow: [BoxShadow(color: AppColors.slate900.op(0.04), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              _item(Icons.home_rounded, 'Home', AppState.tabHome),
              _item(Icons.menu_book_rounded, 'Library', AppState.tabLibrary),
              const SizedBox(width: 72),
              _item(Icons.history_rounded, 'History', AppState.tabHistory),
              _item(Icons.person_rounded, 'Profile', AppState.tabProfile),
            ],
          ),
        ),
      ),
    );
  }
}
