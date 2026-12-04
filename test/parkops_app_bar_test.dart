import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/features/profile/data/models/user_profile.dart';
import 'package:pbl_parkops/features/profile/presentation/providers/profile_provider.dart';
import 'package:pbl_parkops/theme/app_colors.dart';
import 'package:pbl_parkops/widgets/parkops_app_bar.dart';

/// Static profile so the app bar never reaches Firebase in tests.
class _FakeProfile extends ProfileNotifier {
  @override
  UserProfile build() => UserProfile(
    name: 'Test User',
    email: 'test@example.com',
    bio: '',
    nim: '12345678',
  );
}

Widget _app({required bool isGuest}) {
  return ProviderScope(
    overrides: [
      profileProvider.overrideWith(_FakeProfile.new),
      isGuestProvider.overrideWithValue(isGuest),
    ],
    child: const MaterialApp(
      home: Scaffold(
        appBar: ParkOpsAppBar(section: 'PARKOPS', title: 'Home'),
      ),
    ),
  );
}

void main() {
  testWidgets('profile menu uses themed background and icons', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(isGuest: false));

    final menuButton = tester.widget<PopupMenuButton<String>>(
      find.byType(PopupMenuButton<String>),
    );
    expect(menuButton.color, AppColors.paper);
    expect(menuButton.position, PopupMenuPosition.under);
    expect(menuButton.offset, const Offset(-12, 8));

    await tester.tap(find.byTooltip('Open profile menu'));
    await tester.pumpAndSettle();

    final buttonRect = tester.getRect(find.byTooltip('Open profile menu'));
    final profileRect = tester.getRect(find.text('Profile'));
    expect(profileRect.top, greaterThanOrEqualTo(buttonRect.bottom));
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
  });

  testWidgets('guest menu offers Login instead of Logout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(isGuest: true));

    await tester.tap(find.byTooltip('Open profile menu'));
    await tester.pumpAndSettle();

    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Logout'), findsNothing);
    expect(find.byIcon(Icons.login_rounded), findsOneWidget);
  });

  testWidgets('guest tapping Profile is asked to login first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(isGuest: true));

    await tester.tap(find.byTooltip('Open profile menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(
      find.text('You must login first to open Profile.'),
      findsOneWidget,
    );
  });

  testWidgets('guest tapping Settings is asked to login first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(isGuest: true));

    await tester.tap(find.byTooltip('Open profile menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(
      find.text('You must login first to open Settings.'),
      findsOneWidget,
    );
  });
}
