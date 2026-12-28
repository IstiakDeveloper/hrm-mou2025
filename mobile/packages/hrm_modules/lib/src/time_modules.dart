import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_attendance.dart';
import 'time_leave.dart';
import 'time_movement.dart';
import 'time_settings.dart';

const attendanceMovementModule = ModuleSpec(
  id: 'attendance-movement',
  title: 'হাজিরা ও মুভমেন্ট',
  subtitle: 'দৈনিক হাজিরা, মুভমেন্ট, লগ বুক ও জরিমানা',
  icon: Icons.fingerprint,
  color: Color(0xFF1F6F8B),
  groups: [
    ModuleGroup(title: 'হাজিরা', resources: [attendanceResource, monthlyAttendanceResource, dailyBranchSummaryResource]),
    ModuleGroup(title: 'মুভমেন্ট', resources: [movementResource, logBookResource, logBookPaymentResource]),
    ModuleGroup(title: 'জরিমানা', resources: [myPenaltyResource, absentResolutionResource, penaltyAdminResource]),
    ModuleGroup(title: 'হাজিরা মেশিন', resources: [deviceResource, devicePushResource, biometricIdResource]),
    ModuleGroup(
      title: 'হাজিরার সেটিংস',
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
  title: 'ছুটি',
  subtitle: 'ছুটির আবেদন, অনুমোদন ও ব্যালেন্স',
  icon: Icons.beach_access_outlined,
  color: Color(0xFF7A5C99),
  groups: [
    ModuleGroup(title: 'আবেদন', resources: [leaveApplicationResource]),
    ModuleGroup(title: 'ব্যালেন্স', resources: [leaveBalanceResource, leaveBalanceAdminResource]),
    ModuleGroup(title: 'সেটিংস', resources: [leaveTypeResource, leaveTierResource]),
  ],
);
