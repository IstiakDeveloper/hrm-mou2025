import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_changes.dart';
import 'hr_employees.dart';
import 'hr_evaluations.dart';
import 'hr_exit.dart';
import 'hr_organization.dart';

const humanResourcesModule = ModuleSpec(
  id: 'human-resources',
  title: 'Human Resources',
  subtitle: 'Employees, transfers, promotions, evaluations and clearance',
  icon: Icons.groups_2_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'Employees', resources: employeeResources),
    ModuleGroup(title: 'Job Changes', resources: changeResources),
    ModuleGroup(title: 'Evaluations', resources: evaluationResources),
    ModuleGroup(title: 'Exit & Clearance', resources: exitResources),
    ModuleGroup(title: 'Organization', resources: organizationResources),
    ModuleGroup(title: 'Holidays', resources: [holidaysResource]),
  ],
);
