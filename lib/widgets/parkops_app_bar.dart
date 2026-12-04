import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../routes.dart';
import '../theme/app_colors.dart';
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/profile/presentation/providers/profile_provider.dart';

class ParkOpsAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final String section;
  final String title;
  const ParkOpsAppBar({super.key, required this.section, required this.title});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(authControllerProvider.notifier).signOut();
    if (error != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    navigator.pushNamedAndRemoveUntil(Routes.login, (_) => false);
  }

  /// Accounts are required for Profile and Settings; guests get a prompt
  /// instead of a screen they cannot use.
  void _requireLogin(BuildContext context, String screen) {
    final navigator = Navigator.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('You must login first to open $screen.'),
          action: SnackBarAction(
            label: 'Login',
            onPressed: () => navigator.pushNamed(Routes.login),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(profileProvider);
    final isGuest = ref.watch(isGuestProvider);
    final hasAvatar =
        user.avatarPath != null && File(user.avatarPath!).existsSync();
    final palette = context.palette;

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: palette.paper,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: kToolbarHeight + 8,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section,
            style: TextStyle(fontSize: 11, color: palette.mist),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: palette.navy,
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Open profile menu',
          padding: EdgeInsets.zero,
          position: PopupMenuPosition.under,
          offset: const Offset(-12, 8),
          color: palette.paper,
          surfaceTintColor: palette.paper,
          onSelected: (value) {
            // Updated routing logic to handle the profile selection
            if (value == 'profile') {
              if (isGuest) {
                _requireLogin(context, 'Profile');
                return;
              }
              Navigator.of(context).pushNamed(Routes.profile);
            } else if (value == 'settings') {
              if (isGuest) {
                _requireLogin(context, 'Settings');
                return;
              }
              Navigator.of(context).pushNamed(Routes.settings);
            } else if (value == 'login') {
              Navigator.of(context).pushNamed(Routes.login);
            } else if (value == 'logout') {
              _logout(context, ref);
            }
          },
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(Icons.person_outline_rounded, color: palette.navy),
                  const SizedBox(width: 12),
                  Text('Profile', style: TextStyle(color: palette.navy)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'settings',
              child: Row(
                children: [
                  Icon(Icons.settings_rounded, color: palette.navy),
                  const SizedBox(width: 12),
                  Text('Settings', style: TextStyle(color: palette.navy)),
                ],
              ),
            ),
            if (isGuest)
              PopupMenuItem(
                value: 'login',
                child: Row(
                  children: [
                    Icon(Icons.login_rounded, color: palette.navy),
                    const SizedBox(width: 12),
                    Text('Login', style: TextStyle(color: palette.navy)),
                  ],
                ),
              )
            else
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, color: palette.navy),
                    const SizedBox(width: 12),
                    Text('Logout', style: TextStyle(color: palette.navy)),
                  ],
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF181919), Color(0x3C140C5C)],
                ),
                image: hasAvatar
                    ? DecorationImage(
                        image: FileImage(File(user.avatarPath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: hasAvatar
                  ? null
                  : const Icon(
                      Icons.local_parking,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}