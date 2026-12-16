import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../../core/providers.dart';
import '../../../../features/auth/presentation/providers/auth_providers.dart';
import '../../../../features/parking/data/camera_feeds.dart';
import '../../../../features/parking/domain/entities/parking_zone.dart';
import '../../../../features/parking/presentation/providers/parking_providers.dart';
import '../../../../routes.dart';
import '../../../../theme/app_colors.dart';
import '../../../../widgets/parkops_app_bar.dart';
import '../../data/notification_repeat.dart';
import '../../data/parking_notification_service.dart';
import '../../data/settings_preference_keys.dart';
import '../providers/settings_providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with WidgetsBindingObserver {
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  String _favoriteLotId = defaultCameraId;
  bool _dailyNotificationEnabled = false;
  int _notificationMinuteOfDay = 8 * 60;
  int _notificationRepeatDays = everyDayNotificationRepeatMask;
  NotificationRepeatPreset _notificationRepeatPreset =
      NotificationRepeatPreset.everyDay;
  bool _savingNotification = false;
  bool? _notificationsAllowed;
  bool? _exactAlarmsAllowed;
  String? _notificationPermissionMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final preferences = ref.read(sharedPreferencesProvider);
    _favoriteLotId =
        preferences.getString(SettingsPreferenceKeys.favoriteLotId) ??
        defaultCameraId;
    _dailyNotificationEnabled =
        preferences.getBool(SettingsPreferenceKeys.dailyNotificationEnabled) ??
        false;
    _notificationMinuteOfDay =
        preferences.getInt(SettingsPreferenceKeys.notificationMinuteOfDay) ??
        8 * 60;
    _notificationRepeatDays =
        preferences.getInt(SettingsPreferenceKeys.notificationRepeatDays) ??
        everyDayNotificationRepeatMask;
    _notificationRepeatPreset = notificationPresetFromMask(
      _notificationRepeatDays,
    );
    unawaited(_refreshNotificationPermissionStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshNotificationPermissionStatus());
    }
  }

  /// Reads notification access again on entry/resume so revoked permissions
  /// are reflected after the user returns from device settings.
  Future<bool?> _refreshNotificationPermissionStatus() async {
    bool? notificationsAllowed;
    bool? exactAlarmsAllowed;
    String? message;
    try {
      if (kIsWeb) return null;
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final android = _localNotifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          if (android == null) {
            throw StateError('Android notification APIs are unavailable.');
          }
          notificationsAllowed = await android.areNotificationsEnabled();
          exactAlarmsAllowed = await android.canScheduleExactNotifications();
          if (notificationsAllowed != true) {
            message = 'Notifications are disabled for ParkOps. Enable them in app settings to receive daily summaries.';
          } else if (exactAlarmsAllowed != true) {
            message = 'Allow alarms and reminders for ParkOps to deliver scheduled summaries.';
          }
        case TargetPlatform.iOS:
          final ios = _localNotifications
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >();
          if (ios == null) {
            throw StateError('iOS notification APIs are unavailable.');
          }
          final permissions = await ios.checkPermissions();
          notificationsAllowed = permissions?.isAlertEnabled ?? false;
          if (notificationsAllowed != true) {
            message = 'Notifications are disabled for ParkOps. Enable them in app settings to receive daily summaries.';
          }
        case TargetPlatform.macOS:
          final macOS = _localNotifications
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >();
          if (macOS == null) {
            throw StateError('macOS notification APIs are unavailable.');
          }
          final permissions = await macOS.checkPermissions();
          notificationsAllowed = permissions?.isAlertEnabled ?? false;
          if (notificationsAllowed != true) {
            message = 'Notifications are disabled for ParkOps. Enable them in app settings to receive daily summaries.';
          }
        case TargetPlatform.fuchsia:
        case TargetPlatform.linux:
        case TargetPlatform.windows:
          return null;
      }
    } on Object {
      notificationsAllowed = false;
      exactAlarmsAllowed = null;
      message = 'Could not verify notification access. Check your device settings to use daily summaries.';
    }

    if (!mounted) return null;
    setState(() {
      _notificationsAllowed = notificationsAllowed;
      _exactAlarmsAllowed = exactAlarmsAllowed;
      _notificationPermissionMessage = message;
    });
    return notificationsAllowed == true &&
        (exactAlarmsAllowed == null || exactAlarmsAllowed == true);
  }

  Future<void> _openNotificationSettings() async {
    try {
      final opened = await _localNotifications.openAppNotificationSettings();
      if (opened == false && mounted) {
        _showMessage(
          'Could not open notification settings. Open device Settings > Apps > ParkOps.',
        );
      }
    } on Object {
      _showMessage(
        'Could not open notification settings. Open device Settings > Apps > ParkOps.',
      );
    }
  }

  Future<void> _openExactAlarmSettings() async {
    try {
      final android = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) {
        _showMessage('Android alarm settings are unavailable.');
        return;
      }
      // This system settings screen is opened only after the user taps the
      // explicit action below; enabling a schedule never requests permission.
      await android.requestExactAlarmsPermission();
    } on Object {
      _showMessage(
        'Could not open alarm settings. Open device Settings > Apps > ParkOps > Alarms & reminders.',
      );
    }
  }

  TimeOfDay get _notificationTime => TimeOfDay(
    hour: _notificationMinuteOfDay ~/ 60,
    minute: _notificationMinuteOfDay % 60,
  );

  Future<void> _setCameraOverlay(bool enabled) async {
    final saved = await ref
        .read(cameraOverlayPreferenceProvider.notifier)
        .setEnabled(enabled);
    if (!mounted) return;
    if (!saved) {
      _showMessage('Could not save the camera preference.');
      return;
    }
  }

  Future<void> _setFavoriteLot(String? lotId) async {
    if (lotId == null) return;
    if (_dailyNotificationEnabled) {
      await _saveNotificationSettings(
        favoriteLotId: lotId,
        minuteOfDay: _notificationMinuteOfDay,
        repeatDays: _notificationRepeatDays,
      );
      return;
    }
    final saved = await ref
        .read(sharedPreferencesProvider)
        .setString(SettingsPreferenceKeys.favoriteLotId, lotId);
    if (!mounted) return;
    if (!saved) {
      _showMessage('Could not save your favorite lot.');
      return;
    }
    setState(() => _favoriteLotId = lotId);
  }

  Future<void> _chooseNotificationTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _notificationTime,
    );
    if (selected == null || !mounted) return;
    final minuteOfDay = selected.hour * 60 + selected.minute;
    if (_dailyNotificationEnabled) {
      await _saveNotificationSettings(
        favoriteLotId: _favoriteLotId,
        minuteOfDay: minuteOfDay,
        repeatDays: _notificationRepeatDays,
      );
      return;
    }
    final saved = await ref
        .read(sharedPreferencesProvider)
        .setInt(SettingsPreferenceKeys.notificationMinuteOfDay, minuteOfDay);
    if (!mounted) return;
    if (!saved) {
      _showMessage('Could not save the notification time.');
      return;
    }
    setState(() => _notificationMinuteOfDay = minuteOfDay);
  }

  Future<void> _setRepeatPreset(NotificationRepeatPreset? preset) async {
    if (preset == null) return;
    final customMask = isValidNotificationRepeatMask(_notificationRepeatDays)
        ? _notificationRepeatDays
        : weekdaysNotificationRepeatMask;
    final repeatDays = notificationMaskForPreset(
      preset,
      customMask: customMask,
    );
    setState(() {
      _notificationRepeatPreset = preset;
      _notificationRepeatDays = repeatDays;
    });
    await _applyRepeatDays(repeatDays);
  }

  Future<void> _setRepeatDay(int chipIndex, bool selected) async {
    final weekday = notificationWeekdayFromChipIndex(chipIndex);
    final bit = 1 << (weekday - 1);
    final repeatDays = selected
        ? _notificationRepeatDays | bit
        : _notificationRepeatDays & ~bit;
    setState(() {
      _notificationRepeatPreset = NotificationRepeatPreset.custom;
      _notificationRepeatDays = repeatDays;
    });
    await _applyRepeatDays(repeatDays);
  }

  /// Persists a validated repeat mask, rescheduling immediately when the
  /// daily summary is already enabled.
  Future<void> _applyRepeatDays(int repeatDays) async {
    if (!isValidNotificationRepeatMask(repeatDays)) {
      _showMessage('Select at least one day for the notification schedule.');
      return;
    }
    if (_dailyNotificationEnabled) {
      await _saveNotificationSettings(
        favoriteLotId: _favoriteLotId,
        minuteOfDay: _notificationMinuteOfDay,
        repeatDays: repeatDays,
      );
      return;
    }
    final saved = await ref
        .read(sharedPreferencesProvider)
        .setInt(SettingsPreferenceKeys.notificationRepeatDays, repeatDays);
    if (!saved && mounted) {
      _showMessage('Could not save the notification schedule.');
    }
  }

  Future<void> _toggleDailyNotification(bool enabled) async {
    if (!enabled) {
      setState(() => _savingNotification = true);
      try {
        await ParkingNotificationService.instance.cancelDailySummary();
        if (!mounted) return;
        final saved = await ref
            .read(sharedPreferencesProvider)
            .setBool(SettingsPreferenceKeys.dailyNotificationEnabled, false);
        if (!saved) {
          _showMessage('Could not save the notification preference.');
          return;
        }
        setState(() => _dailyNotificationEnabled = false);
      } on PlatformException catch (error) {
        _showMessage('Could not cancel the notification: ${error.message}');
      } on UnsupportedError catch (error) {
        _showMessage(error.message ?? 'Notifications are not supported here.');
      } on StateError catch (error) {
        _showMessage(error.message);
      } finally {
        if (mounted) setState(() => _savingNotification = false);
      }
      return;
    }

    await _saveNotificationSettings(
      favoriteLotId: _favoriteLotId,
      minuteOfDay: _notificationMinuteOfDay,
      repeatDays: _notificationRepeatDays,
      enableAfterSave: true,
    );
  }

  Future<void> _saveNotificationSettings({
    required String favoriteLotId,
    required int minuteOfDay,
    required int repeatDays,
    bool enableAfterSave = false,
  }) async {
    if (!isValidNotificationRepeatMask(repeatDays)) {
      _showMessage('Select at least one day for the notification schedule.');
      return;
    }
    setState(() => _savingNotification = true);
    try {
      final permissionsAvailable = await _refreshNotificationPermissionStatus();
      if (!mounted) return;
      if (permissionsAvailable != true) {
        _showMessage(
          _notificationPermissionMessage ??
              'Notification permissions are unavailable on this device.',
        );
        return;
      }
      final notificationService = ParkingNotificationService.instance;
      await notificationService.scheduleDailySummary(
        favoriteLotId: favoriteLotId,
        minuteOfDay: minuteOfDay,
        repeatDays: repeatDays,
      );
      if (!mounted) return;
      final preferences = ref.read(sharedPreferencesProvider);
      final favoriteSaved = await preferences.setString(
        SettingsPreferenceKeys.favoriteLotId,
        favoriteLotId,
      );
      final timeSaved = await preferences.setInt(
        SettingsPreferenceKeys.notificationMinuteOfDay,
        minuteOfDay,
      );
      final repeatSaved = await preferences.setInt(
        SettingsPreferenceKeys.notificationRepeatDays,
        repeatDays,
      );
      final enabledSaved = enableAfterSave
          ? await preferences.setBool(
              SettingsPreferenceKeys.dailyNotificationEnabled,
              true,
            )
          : true;
      if (!favoriteSaved || !timeSaved || !repeatSaved || !enabledSaved) {
        _showMessage('Could not save all notification preferences.');
        return;
      }
      setState(() {
        _favoriteLotId = favoriteLotId;
        _notificationMinuteOfDay = minuteOfDay;
        _notificationRepeatDays = repeatDays;
        _dailyNotificationEnabled = true;
      });
    } on PlatformException catch (error) {
      _showMessage('Could not schedule the notification: ${error.message}');
    } on UnsupportedError catch (error) {
      _showMessage(error.message ?? 'Notifications are not supported here.');
    } on StateError catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _savingNotification = false);
    }
  }

  Future<void> _setDarkMode(bool isDark) async {
    final saved = await ref
        .read(darkModePreferenceProvider.notifier)
        .setEnabled(isDark);
    if (!mounted) return;
    if (!saved) {
      _showMessage('Could not save the display preference.');
    }
  }

  Future<void> _logout() async {
    final error = await ref.read(authControllerProvider.notifier).signOut();
    if (!mounted) return;
    if (error != null) {
      _showMessage(error);
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildRepeatDayChip(int chipIndex, String label) {
    final palette = context.palette;
    final weekday = notificationWeekdayFromChipIndex(chipIndex);
    final active = _notificationRepeatDays & (1 << (weekday - 1)) != 0;
    return ChoiceChip(
      key: ValueKey('notification-repeat-day-$label'),
      label: Text(label),
      selected: active,
      showCheckmark: false,
      onSelected: _savingNotification
          ? null
          : (selected) => _setRepeatDay(chipIndex, selected),
      selectedColor: palette.tealSoft,
      backgroundColor: palette.paper,
      side: BorderSide(color: active ? palette.teal : palette.line),
      labelStyle: TextStyle(
        color: active ? palette.teal : palette.navy,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cameraOverlayEnabled = ref.watch(cameraOverlayPreferenceProvider);
    final darkMode = ref.watch(darkModePreferenceProvider);
    final zonesAsync = ref.watch(zonesStreamProvider);
    final zones = zonesAsync.value ?? const <ParkingZone>[];
    final favoriteLotExists = zones.any((zone) => zone.id == _favoriteLotId);
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.paper,
      appBar: const ParkOpsAppBar(section: 'PARKOPS', title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          _sectionTitle('Preferences'),
          _settingsCard([
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Camera preferences',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SwitchListTile(
              key: const ValueKey('camera-overlay-setting'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Detection overlay',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text('Show bay detection on the camera view'),
              value: cameraOverlayEnabled,
              activeTrackColor: palette.navy,
              onChanged: _setCameraOverlay,
            ),
            Divider(height: 1, color: palette.line),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Favorite lot',
                    style: TextStyle(
                      color: palette.navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: zonesAsync.when(
                    data: (zones) => Text(
                      zones.isEmpty
                          ? 'No parking lots available.'
                          : 'Used for your daily parking summary',
                    ),
                    loading: () => const Text('Loading parking lots...'),
                    error: (_, _) => const Text('Could not load parking lots.'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8, bottom: 8),
                  child: DropdownButton<String>(
                    key: const ValueKey('favorite-lot-setting'),
                    isExpanded: true,
                    value: favoriteLotExists ? _favoriteLotId : null,
                    items: [
                      for (final zone in zones)
                        DropdownMenuItem(
                          value: zone.id,
                          child: Text(
                            zone.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _savingNotification || zones.isEmpty
                        ? null
                        : _setFavoriteLot,
                  ),
                ),
              ],
            ),
            Divider(height: 1, color: palette.line),
            ListTile(
              key: const ValueKey('notification-time-setting'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Daily notification',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Uses the latest live camera results when saved',
              ),
              trailing: TextButton(
                onPressed: _savingNotification ? null : _chooseNotificationTime,
                child: Text(_notificationTime.format(context)),
              ),
            ),
            Divider(height: 1, color: palette.line),
            ListTile(
              key: const ValueKey('notification-repeat-setting'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Repeat',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                _notificationRepeatDays == 0
                    ? 'No days selected'
                    : notificationRepeatLabel(_notificationRepeatDays),
              ),
              trailing: DropdownButton<NotificationRepeatPreset>(
                key: const ValueKey('notification-repeat-preset-setting'),
                value: _notificationRepeatPreset,
                items: const [
                  DropdownMenuItem(
                    value: NotificationRepeatPreset.everyDay,
                    child: Text('Every day'),
                  ),
                  DropdownMenuItem(
                    value: NotificationRepeatPreset.weekdays,
                    child: Text('Mon–Fri'),
                  ),
                  DropdownMenuItem(
                    value: NotificationRepeatPreset.custom,
                    child: Text('Custom'),
                  ),
                ],
                onChanged: _savingNotification ? null : _setRepeatPreset,
              ),
            ),
            if (_notificationRepeatPreset == NotificationRepeatPreset.custom)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (
                      var index = 0;
                      index < notificationWeekdayLabels.length;
                      index++
                    )
                      _buildRepeatDayChip(
                        index,
                        notificationWeekdayLabels[index],
                      ),
                  ],
                ),
              ),
            Divider(height: 1, color: palette.line),
            SwitchListTile(
              key: const ValueKey('daily-notification-setting'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Send daily summary',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              value: _dailyNotificationEnabled,
              activeTrackColor: palette.navy,
              onChanged: _savingNotification ? null : _toggleDailyNotification,
            ),
            if (_notificationPermissionMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 10),
                child: Container(
                  key: const ValueKey('notification-permission-warning'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.notifications_off_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _notificationPermissionMessage!,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 13,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 0,
                        children: [
                          if (_notificationsAllowed != true)
                            TextButton.icon(
                              key: const ValueKey('open-notification-settings'),
                              onPressed: _openNotificationSettings,
                              icon: const Icon(Icons.settings_outlined),
                              label: const Text('Open notification settings'),
                            ),
                          if (defaultTargetPlatform == TargetPlatform.android &&
                              _exactAlarmsAllowed != true)
                            TextButton.icon(
                              key: const ValueKey('open-exact-alarm-settings'),
                              onPressed: _openExactAlarmSettings,
                              icon: const Icon(Icons.alarm_outlined),
                              label: const Text('Open alarm settings'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 22),
          _sectionTitle('Display'),
          _settingsCard([
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Theme preference',
                style: TextStyle(
                  color: palette.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text('Switch between light and dark mode'),
              trailing: SegmentedButton<bool>(
                key: const ValueKey('theme-preference-setting'),
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined),
                  ),
                ],
                selected: {darkMode},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    _setDarkMode(selection.first),
              ),
            ),
          ]),
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              key: const ValueKey('logout-setting'),
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.full,
                side: const BorderSide(color: AppColors.full),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      title,
      style: TextStyle(
        color: context.palette.navy,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _settingsCard(List<Widget> children) => Material(
    color: context.palette.card,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(children: children),
    ),
  );
}
