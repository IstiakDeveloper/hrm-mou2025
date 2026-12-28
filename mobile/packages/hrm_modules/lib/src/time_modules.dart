import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_attendance.dart';
import 'time_leave.dart';
import 'time_movement.dart';
import 'time_settings.dart';

const attendanceMovementModule = ModuleSpec(
  id: 'attendance-movement',
  title: 'Attendance & Movement',
  subtitle: 'Daily attendance, movements, log books and penalties',
  icon: Icons.fingerprint,
  color: Color(0xFF1F6F8B),
  groups: [
    ModuleGroup(title: 'Attendance', resources: [attendanceResource, monthlyAttendanceResource, dailyBranchSummaryResource]),
    ModuleGroup(title: 'Movement', resources: [movementResource, logBookResource, logBookPaymentResource]),
    ModuleGroup(title: 'Penalties', resources: [myPenaltyResource, absentResolutionResource, penaltyAdminResource]),
    ModuleGroup(title: 'Attendance Devices', resources: [deviceResource, devicePushResource, biometricIdResource]),
    ModuleGroup(
      title: 'Attendance Settings',
      resources: [
        attendanceSettingResource,
        employeeTimeResource,
        officeOpenDateResource,
        multiDayBranchResource,
        employeeBranchResource,
        projectBranchResource,
        movementAutoAttendanceResource,
        bulkAttendanceSwitchResource,
      ],
    ),
  ],
);

const leaveModule = ModuleSpec(
  id: 'leave',
  title: 'Leave',
  subtitle: 'Leave applications, approval and balances',
  icon: Icons.beach_access_outlined,
  color: Color(0xFF7A5C99),
  groups: [
    ModuleGroup(title: 'Application', resources: [leaveApplicationResource]),
    ModuleGroup(title: 'Balance', resources: [leaveBalanceResource, leaveBalanceAdminResource]),
    ModuleGroup(title: 'Settings', resources: [leaveTypeResource, leaveTierResource]),
  ],
);
