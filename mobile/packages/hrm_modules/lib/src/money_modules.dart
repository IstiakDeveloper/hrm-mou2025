import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'money_fund_specs.dart';
import 'money_loan_specs.dart';

const employeeLoanModule = ModuleSpec(
  id: 'employee-loan',
  title: 'কর্মী ঋণ',
  subtitle: 'আবেদন, অনুমোদন, কিস্তি ও আদায়',
  icon: Icons.volunteer_activism_outlined,
  color: Color(0xFF96652A),
  groups: [
    ModuleGroup(title: 'আমার ঋণ', resources: [myLoanApplications, myLoans, loanRecommendations]),
    ModuleGroup(title: 'আবেদন ও অনুমোদন', resources: [newLoanApplication, loanApplications, loanApplicationsAdmin, loanApproval, loanDisburse, secondMotorcycleLoan]),
    ModuleGroup(title: 'ঋণ রেজিস্টার', resources: [loanRegister, loanRegisterAdmin, loanMigration, loanRollback, migrationRollback, loanTransfer]),
    ModuleGroup(title: 'কিস্তি আদায়', resources: [loanCollection, loanCollectionRollback]),
    ModuleGroup(title: 'সেটআপ', resources: [loanPolicies, loanCommittees, loanCommitteesEditor]),
  ],
);

const staffFundModule = ModuleSpec(
  id: 'staff-fund',
  title: 'স্টাফ ফান্ড',
  subtitle: 'PF, গ্র্যাচুইটি, সিকিউরিটি ফান্ড ও চূড়ান্ত পাওনা',
  icon: Icons.savings_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'আমার ফান্ড', resources: [myPf, myGratuity, mySecurityFund]),
    ModuleGroup(title: 'PF', resources: [pfRegister, pfEntry, pfWithdrawals, pfTransfers, pfInterestPreview, pfInterestRuns, pfSummary, pfMonthly]),
    ModuleGroup(title: 'গ্র্যাচুইটি', resources: [gratuityList, gratuityPayments, gratuityRules]),
    ModuleGroup(title: 'সিকিউরিটি ফান্ড', resources: [securityFund, securityFundNew, securityFundInterest, securityFundImport]),
    ModuleGroup(title: 'চূড়ান্ত পাওনা', resources: [finalPayments, finalPaymentNew, financialStatement]),
  ],
);
