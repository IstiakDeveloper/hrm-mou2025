import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_changes.dart';
import 'hr_employees.dart';
import 'hr_evaluations.dart';
import 'hr_exit.dart';
import 'hr_organization.dart';

const humanResourcesModule = ModuleSpec(
  id: 'human-resources',
  title: 'মানবসম্পদ',
  subtitle: 'কর্মী, বদলি, পদোন্নতি, মূল্যায়ন ও ছাড়পত্র',
  icon: Icons.groups_2_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'কর্মী', resources: employeeResources),
    ModuleGroup(title: 'চাকরির পরিবর্তন', resources: changeResources),
    ModuleGroup(title: 'মূল্যায়ন', resources: evaluationResources),
    ModuleGroup(title: 'বিদায় ও ছাড়পত্র', resources: exitResources),
    ModuleGroup(title: 'প্রতিষ্ঠান', resources: organizationResources),
    ModuleGroup(title: 'ছুটির দিন', resources: [holidaysResource]),
  ],
);
