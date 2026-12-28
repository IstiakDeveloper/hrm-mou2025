import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:resource_kit/resource_kit.dart';

import 'location_probe.dart';

/// Why neither button is available. Never says "done" unless attendance really exists.
String closedAttendanceMessage(AttendanceStatus status) => status.isWeekend
    ? 'Today is a weekend.'
    : status.alreadyCheckedOut
    ? 'Attendance is completed for today.'
    : status.eligibleBranches.isEmpty
    ? 'The GPS area of your branch is not set, so attendance cannot be given from the app. Please inform HR or IT.'
    : 'Attendance is not available right now.';

/// The employee's own GPS attendance and history.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, this.locate = readLocation});

  final Future<LocationReading> Function() locate;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> with WidgetsBindingObserver {
  AttendanceStatus? _status;
  List<AttendanceHistoryItem> _history = const [];
  LocationReading? _location;
  Object? _error;
  String? _punchError;
  bool _punching = false;
  Duration _clockOffset = Duration.zero;
  Timer? _tick;
  bool _reloading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {});
      if (_status != null && !_reloading && !_punching && isoDate(_now) != _status!.date) _load();
    });
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  DateTime get _now => dhakaNow().add(_clockOffset);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may return from settings, or on another day.
    if (state == AppLifecycleState.resumed && !_punching && !_reloading) _load();
  }

  Future<void> _load() async {
    _reloading = true;
    setState(() => _error = null);
    try {
      final status = await ServiceLocator.api.attendanceStatus();
      final history = await ServiceLocator.api.attendanceHistory();
      if (!mounted) return;
      final server = parseDate(status.serverTime);
      setState(() {
        _status = status;
        _history = history;
        if (server != null) _clockOffset = server.difference(dhakaNow());
      });
      if (status.canCheckIn || status.canCheckOut) await _locate();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      _reloading = false;
    }
  }

  Future<LocationReading> _locate() async {
    setState(() => _location = null);
    final reading = await widget.locate();
    if (mounted) setState(() => _location = reading);
    return reading;
  }

  Future<void> _punch(bool checkIn) async {
    setState(() {
      _punching = true;
      _punchError = null;
    });
    try {
      // Always a fresh fix: the user may have walked since the screen opened.
      final reading = await _locate();
      if (!reading.usable) {
        if (mounted) showMessage(context, locationMessage(reading.problem!), error: true);
        return;
      }
      final position = reading.position!;
      final device = await ServiceLocator.sessionStore.deviceId();
      final call = checkIn ? ServiceLocator.api.checkIn : ServiceLocator.api.checkOut;
      final result = await call(lat: position.latitude, lng: position.longitude, accuracy: position.accuracy, deviceFingerprint: device);
      if (!mounted) return;
      setState(() => _status = result.status);
      await MousumiFeedback.receipt(
        context,
        title: checkIn ? 'Checked In' : 'Checked Out',
        message: '${date(result.status.date)}, ${time(checkIn ? result.status.checkIn : result.status.checkOut)}\n${result.receipt?.branchName ?? ''}',
      );
      await _load();
    } catch (error) {
      final failure = mapDioError(error);
      if (failure.retryable && mounted) {
        // The reply may be lost after the server saved it, so ask before showing a failure.
        final before = checkIn ? _status?.alreadyCheckedIn : _status?.alreadyCheckedOut;
        await _load();
        final after = checkIn ? _status?.alreadyCheckedIn : _status?.alreadyCheckedOut;
        if (before != after && after == true) return;
      }
      if (mounted) setState(() => _punchError = readableMessage(failure.message));
    } finally {
      if (mounted) setState(() => _punching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('My Attendance')),
      body: _error != null && status == null
          ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
          : status == null
              ? const SkeletonList(count: 3)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [_today(status), const SizedBox(height: 22), ..._past()]),
                ),
    );
  }

  Widget _today(AttendanceStatus status) {
    final theme = Theme.of(context).textTheme;
    final open = status.canCheckIn || status.canCheckOut;
    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(time(_now.toIso8601String().substring(11)), textAlign: TextAlign.center, style: theme.displaySmall?.copyWith(color: MousumiColors.brandPrimary)),
          Text(date(status.date), textAlign: TextAlign.center, style: theme.bodyMedium),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: MetricTile(label: 'Check In', value: status.checkIn == null ? '—' : time(status.checkIn))),
            const SizedBox(width: 10),
            Expanded(child: MetricTile(label: 'Check Out', value: status.checkOut == null ? '—' : time(status.checkOut))),
          ]),
          const SizedBox(height: 16),
          if (open) _place(status) else NoticeBanner(message: closedAttendanceMessage(status), tone: status.alreadyCheckedOut || status.isWeekend ? StatusTone.success : StatusTone.warning),
          if (_punchError != null) NoticeBanner(message: _punchError!, tone: StatusTone.error),
          if (status.canCheckIn) PrimaryButton(key: const Key('check-in'), label: 'Check In', loading: _punching, onPressed: _punching ? null : () => _punch(true)),
          if (status.canCheckIn && status.canCheckOut) const SizedBox(height: 10),
          if (status.canCheckOut) PrimaryButton(key: const Key('check-out'), label: 'Check Out', loading: _punching, onPressed: _punching ? null : () => _punch(false)),
        ],
      ),
    );
  }

  Widget _place(AttendanceStatus status) {
    final location = _location;
    if (location == null) return const NoticeBanner(message: 'Getting location…');
    final problem = location.problem;
    if (problem == null) {
      return NoticeBanner(message: '${status.eligibleBranches.map((b) => b.name).join(', ')}\nGPS accuracy ±${location.position!.accuracy.round()} m', tone: StatusTone.success);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NoticeBanner(message: locationMessage(problem), tone: StatusTone.warning),
        TextButton.icon(
          onPressed: switch (problem) {
            LocationProblem.off => Geolocator.openLocationSettings,
            LocationProblem.blocked => Geolocator.openAppSettings,
            _ => _locate,
          },
          icon: const Icon(Icons.my_location),
          label: Text(problem == LocationProblem.off || problem == LocationProblem.blocked ? 'Open Settings' : 'Check Again'),
        ),
      ],
    );
  }

  Iterable<Widget> _past() sync* {
    yield Text('Recent Attendance', style: Theme.of(context).textTheme.titleMedium);
    yield const SizedBox(height: 8);
    if (_history.isEmpty) yield const AppEmptyState(title: 'No Attendance Yet', icon: Icons.event_busy_outlined);
    for (final item in _history) {
      yield Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(date(item.date), style: Theme.of(context).textTheme.titleSmall),
                Text('${item.checkIn == null ? '—' : time(item.checkIn)} to ${item.checkOut == null ? '—' : time(item.checkOut)}', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            if (item.status != null) StatusChip(label: statusLabel(item.status), tone: statusTone(item.status)),
          ]),
        ),
      );
    }
  }
}
