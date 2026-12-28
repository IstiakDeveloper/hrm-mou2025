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
            null when snapshot.hasError => ('হাজিরার তথ্য আসেনি', errorText(snapshot.error!), 'আবার দেখুন'),
            null => ('হাজিরা দেখা হচ্ছে…', ' ', null),
            _ when status.alreadyCheckedOut => ('আজকের হাজিরা সম্পন্ন', 'এসেছেন ${time(status.checkIn)} · গেছেন ${time(status.checkOut)}', 'বিস্তারিত'),
            _ when status.alreadyCheckedIn => ('চেক-ইন হয়েছে', 'সময় ${time(status.checkIn)}', 'চেক-আউট করুন'),
            _ when status.isWeekend => ('আজ সাপ্তাহিক ছুটি', 'হাজিরা দিতে হবে না', 'বিস্তারিত'),
            _ when status.eligibleBranches.isEmpty => ('এখনো চেক-ইন হয়নি', 'শাখার GPS এলাকা সেট করা নেই', 'বিস্তারিত'),
            _ => ('এখনো চেক-ইন হয়নি', date(status.date), 'চেক-ইন করুন'),
          };
          return SoftCard(
            onTap: _open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.fingerprint, color: MousumiColors.brandPrimary, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: theme.titleMedium), Text(detail, style: theme.bodyMedium)])),
                ]),
                if (button != null) ...[const SizedBox(height: 14), PrimaryButton(label: button, onPressed: _open)],
              ],
            ),
          );
        },
      );
}
