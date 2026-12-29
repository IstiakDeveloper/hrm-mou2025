import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'attendance_screen.dart';

class AttendanceCard extends StatefulWidget {
  const AttendanceCard({super.key});

  @override
  State<AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<AttendanceCard> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Without this, yesterday's attendance stays on the home screen the next morning.
    if (state == AppLifecycleState.resumed) setState(() => _status = ServiceLocator.api.attendanceStatus());
  }

  late Future<AttendanceStatus> _status = ServiceLocator.api.attendanceStatus();

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AttendanceScreen()));
    if (mounted) setState(() => _status = ServiceLocator.api.attendanceStatus());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _status,
        builder: (context, snapshot) {
          final theme = Theme.of(context).textTheme;
          final status = snapshot.data;
          final (title, detail, button) = switch (status) {
            null when snapshot.hasError => ('Could not load attendance', errorText(snapshot.error!), 'Check Again'),
            null => ('Checking attendance…', ' ', null),
            _ when status.alreadyCheckedOut => ('Attendance Completed Today', 'In ${time(status.checkIn)} · Out ${time(status.checkOut)}', 'Details'),
            _ when status.alreadyCheckedIn => ('Checked In', 'At ${time(status.checkIn)}', isDesktopApp ? 'Details' : 'Check Out'),
            _ when status.isWeekend => ('Today is a Weekend', 'No attendance needed', 'Details'),
            _ when status.eligibleBranches.isEmpty => ('Not Checked In Yet', 'Branch GPS area is not set', 'Details'),
            _ when isDesktopApp => ('Not Checked In Yet', 'Check in from the phone app', 'Details'),
            _ => ('Not Checked In Yet', date(status.date), 'Check In'),
          };
          return Material(
            color: MousumiColors.brandPrimary,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _open,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.titleMedium?.copyWith(color: MousumiColors.onPrimary)),
                          const SizedBox(height: 2),
                          Text(detail, style: theme.bodyMedium?.copyWith(color: const Color(0xFFD9F0E2))),
                        ],
                      ),
                    ),
                    if (button != null) ...[
                      const SizedBox(width: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: MousumiColors.surface, foregroundColor: MousumiColors.brandPrimary, minimumSize: const Size(48, 44)),
                        onPressed: _open,
                        child: Text(button),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
}
