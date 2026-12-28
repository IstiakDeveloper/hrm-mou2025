import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'money_fund_specs.dart';
import 'money_loan_specs.dart';

const employeeLoanModule = ModuleSpec(
  id: 'employee-loan',
  title: 'Employee Loan',
  subtitle: 'Applications, approval, installments and collection',
  icon: Icons.volunteer_activism_outlined,
  color: Color(0xFF96652A),
  groups: [
    ModuleGroup(title: 'My Loans', resources: [myLoanApplications, myLoans, loanRecommendations]),
    ModuleGroup(title: 'Applications & Approval', resources: [newLoanApplication, loanApplications, loanApplicationsAdmin, loanApproval, loanDisburse, secondMotorcycleLoan]),
    ModuleGroup(title: 'Loan Register', resources: [loanRegister, loanRegisterAdmin, loanMigration, loanRollback, migrationRollback, loanTransfer]),
    ModuleGroup(title: 'Installment Collection', resources: [loanCollection, loanCollectionRollback]),
    ModuleGroup(title: 'Setup', resources: [loanPolicies, loanCommittees, loanCommitteesEditor]),
  ],
);

const staffFundModule = ModuleSpec(
  id: 'staff-fund',
  title: 'Staff Fund',
  subtitle: 'PF, gratuity, security fund and final settlement',
  icon: Icons.savings_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'My Fund', resources: [myPf, myGratuity, mySecurityFund]),
    ModuleGroup(title: 'PF', resources: [pfRegister, pfEntry, pfWithdrawals, pfTransfers, pfInterestPreview, pfInterestRuns, pfSummary, pfMonthly]),
    ModuleGroup(title: 'Gratuity', resources: [gratuityList, gratuityPayments, gratuityRules]),
    ModuleGroup(title: 'Security Fund', resources: [securityFund, securityFundNew, securityFundInterest, securityFundImport]),
    ModuleGroup(title: 'Final Settlement', resources: [finalPayments, finalPaymentNew, financialStatement]),
  ],
);
