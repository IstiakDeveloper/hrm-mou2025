/**
 * Client-side permission checks (must stay aligned with App\Models\User::hasPermission where relevant).
 */

export const SUPER_ADMIN_ROLE_NAMES = ['Super Admin'];
export const ACCOUNTANT_ROLE_NAMES = ['Accountant'];
export const ACCOUNTANT_SECTION_IDS = ['employee-loan', 'staff-fund', 'fixed-asset', 'inventory'] as const;

const PAYROLL_MODULE_PERMISSIONS = new Set([
  'payroll.view', 'payroll.create', 'payroll.edit', 'payroll.delete',
  'employee-loan.view', 'employee-loan.create', 'employee-loan.edit', 'employee-loan.delete',
  'staff-fund.view', 'staff-fund.create', 'staff-fund.edit', 'staff-fund.delete',
]);

export function isBranchAccount(
  auth: { user?: { account_type?: string } } | null | undefined,
): boolean {
  return auth?.user?.account_type === 'branch';
}

export function isSuperAdmin(auth: { user?: { role?: { name?: string }; roles?: { name?: string }[] } } | null | undefined): boolean {
  if (!auth?.user) return false;
  const primary = auth.user.role?.name;
  if (primary && SUPER_ADMIN_ROLE_NAMES.includes(primary)) return true;
  return !!auth.user.roles?.some((r) => r.name && SUPER_ADMIN_ROLE_NAMES.includes(r.name));
}

export function isVisitor(
  auth: { user?: { is_visitor?: boolean; role?: { name?: string }; roles?: { name?: string }[] } } | null | undefined,
): boolean {
  if (!auth?.user || isSuperAdmin(auth)) return false;
  if (auth.user.is_visitor) return true;
  if (auth.user.role?.name === 'Visitor') return true;
  return !!auth.user.roles?.some((r) => r.name === 'Visitor');
}

export function isAccountant(
  auth: { user?: { role?: { name?: string }; roles?: { name?: string }[] } } | null | undefined,
): boolean {
  if (!auth?.user) return false;
  const primary = auth.user.role?.name;
  if (primary && ACCOUNTANT_ROLE_NAMES.includes(primary)) return true;
  return !!auth.user.roles?.some((r) => r.name && ACCOUNTANT_ROLE_NAMES.includes(r.name));
}

function payrollModuleIsBlocked(
  auth: { user?: { role?: { block_payroll_module?: boolean | number }; roles?: { block_payroll_module?: boolean | number }[] } } | null | undefined,
): boolean {
  if (!auth?.user || isSuperAdmin(auth)) return false;
  const roles = auth.user.roles && auth.user.roles.length > 0
    ? auth.user.roles
    : auth.user.role
      ? [auth.user.role]
      : [];
  return roles.some((role) => role?.block_payroll_module === true || role?.block_payroll_module === 1);
}
export function isDepartmentHead(
  auth: { user?: { is_department_head?: boolean } } | null | undefined,
): boolean {
  return auth?.user?.is_department_head === true;
}

/** Mirrors OrganogramAccessService::hasOrganogramLineRole (permission markers only). */
export function hasOrganogramLineRole(
  auth: { user?: { role?: { permissions?: unknown }; roles?: { name?: string; permissions?: unknown }[] } } | null | undefined,
): boolean {
  if (!auth?.user || isSuperAdmin(auth)) return false;
  const granted = collectGrantedPermissions(auth);
  if (granted.has('employees.admin')) return false;
  const markers = [
    'branch_manager',
    'department_head',
    'organogram.zonal_manager',
    'organogram.regional_manager',
    'organogram.microfinance_director',
    'organogram.microfinance_assistant_director',
    'organogram.executive_director',
  ];
  if (markers.some((p) => granted.has(p))) return true;
  const organogramRoles = [
    'Executive Director',
    'Director (Microfinance)',
    'Assistant Director (Microfinance)',
    'Zonal Manager',
    'Regional Manager',
    'Branch Manager',
    'Department Head',
    'Team Leader',
  ];
  const names = new Set<string>();
  if (auth.user.roles && auth.user.roles.length > 0) {
    auth.user.roles.forEach((r) => r.name && names.add(r.name));
  } else if (auth.user.role?.name) {
    names.add(auth.user.role.name);
  }
  return organogramRoles.some((n) => names.has(n));
}

function addPermissionsFromRaw(set: Set<string>, raw: unknown): void {
  let perms = raw;
  if (typeof perms === 'string') {
    try {
      perms = JSON.parse(perms);
    } catch {
      return;
    }
  }
  if (!Array.isArray(perms)) return;
  perms.forEach((p) => {
    if (typeof p === 'string' && p !== '') set.add(p);
  });
}

/** Merge primary role + pivot roles (same as backend should). */
export function collectGrantedPermissions(auth: { user?: { role?: { permissions?: unknown }; roles?: { permissions?: unknown }[] } } | null | undefined): Set<string> {
  const set = new Set<string>();
  if (!auth?.user) return set;
  if (auth.user.roles && auth.user.roles.length > 0) {
    for (const role of auth.user.roles) {
      if (role.permissions != null) addPermissionsFromRaw(set, role.permissions);
    }
  } else if (auth.user.role?.permissions != null) {
    addPermissionsFromRaw(set, auth.user.role.permissions);
  }
  return set;
}

const PERMISSION_ALIAS_GROUPS: string[][] = [
  ['leave-applications.view', 'leaves.view'],
  ['leave-applications.create', 'leaves.create'],
  ['leave-applications.edit', 'leaves.edit'],
  ['leave-applications.delete', 'leaves.delete'],
  ['leave-applications.approve', 'leaves.approve'],
  ['leave-applications.cancel', 'leaves.create', 'leaves.edit'],
  ['leave-types.view', 'leaves_type.view'],
  ['leave-types.create', 'leaves_type.create'],
  ['leave-types.edit', 'leaves_type.edit'],
  ['leave-types.delete', 'leaves_type.delete'],
  ['employee-loan.view', 'payroll.view'],
  ['employee-loan.create', 'payroll.create'],
  ['employee-loan.edit', 'payroll.edit'],
  ['employee-loan.delete', 'payroll.delete'],
  ['staff-fund.view', 'payroll.view'],
  ['staff-fund.create', 'payroll.create'],
  ['staff-fund.edit', 'payroll.edit'],
  ['staff-fund.delete', 'payroll.delete'],
  ['employees.view', 'employee-loan.view', 'staff-fund.view', 'payroll.view'],
];

export function hasAppPermission(
  auth: { user?: { role?: { name?: string; permissions?: unknown }; roles?: { name?: string; permissions?: unknown }[] } } | null | undefined,
  permission?: string
): boolean {
  if (!permission) return true;
  if (isSuperAdmin(auth)) return true;

  if (isVisitor(auth)) {
    if (!permission.endsWith('.view') && permission !== 'reports.export' && permission !== 'admin.access') {
      return false;
    }
    return collectGrantedPermissions(auth).has(permission);
  }

  if (payrollModuleIsBlocked(auth) && PAYROLL_MODULE_PERMISSIONS.has(permission)) {
    return false;
  }

  const granted = collectGrantedPermissions(auth);
  if (granted.has(permission)) return true;

  if (
    permission.startsWith('resignation-applications.') ||
    permission.startsWith('promotion-evaluations.') ||
    permission.startsWith('confirmation-evaluations.') ||
    permission.startsWith('probation-increment-evaluations.') ||
    permission.startsWith('trainee-evaluations.')
  ) {
    if (hasOrganogramLineRole(auth)) {
      return true;
    }
    const names = new Set<string>();
    if (auth?.user?.roles && auth.user.roles.length > 0) {
      auth.user.roles.forEach((r) => r.name && names.add(r.name));
    } else if (auth?.user?.role?.name) {
      names.add(auth.user.role.name);
    }
    if (
      names.has('Director Finance and Accounts') ||
      names.has('Director Finance and Account') ||
      names.has('Branch Manager') ||
      names.has('Regional Manager') ||
      names.has('Zonal Manager') ||
      names.has('Director (Microfinance)') ||
      names.has('Assistant Director (Microfinance)') ||
      names.has('Executive Director') ||
      names.has('HR Manager') ||
      names.has('HR Admin') ||
      names.has('Assistant Director (HR)')
    ) {
      return true;
    }

    // Check designation for Manager or Director
    const desig = (((auth?.user as any)?.employee?.designation?.name || '') as string).toLowerCase();
    if (
      desig.includes('manager') ||
      desig.includes('director') ||
      desig.includes('ব্যবস্থাপক') ||
      desig.includes('পরিচালক')
    ) {
      return true;
    }
  }

  for (const group of PERMISSION_ALIAS_GROUPS) {
    if (!group.includes(permission)) continue;
    if (group.some((p) => granted.has(p))) return true;
  }

  return false;
}

export function getUserRoleNames(
  auth: { user?: { role?: { name?: string }; roles?: { name?: string }[] } } | null | undefined,
): string[] {
  const set = new Set<string>();
  if (auth?.user?.role?.name) {
    const trimmed = auth.user.role.name.trim();
    if (trimmed) set.add(trimmed);
  }
  if (Array.isArray(auth?.user?.roles)) {
    auth.user.roles.forEach((r) => {
      if (r?.name) {
        const trimmed = r.name.trim();
        if (trimmed) set.add(trimmed);
      }
    });
  }
  return Array.from(set);
}

export function getRoleBadgeStyle(roleName: string): { bg: string; text: string; border: string; ring: string } {
  const lower = (roleName || '').toLowerCase();
  if (lower.includes('super admin')) {
    return {
      bg: 'bg-purple-50',
      text: 'text-purple-700',
      border: 'border-purple-200',
      ring: 'ring-purple-500/20',
    };
  }
  if (lower.includes('admin')) {
    return {
      bg: 'bg-indigo-50',
      text: 'text-indigo-700',
      border: 'border-indigo-200',
      ring: 'ring-indigo-500/20',
    };
  }
  if (lower.includes('hr')) {
    return {
      bg: 'bg-sky-50',
      text: 'text-sky-700',
      border: 'border-sky-200',
      ring: 'ring-sky-500/20',
    };
  }
  if (lower.includes('account') || lower.includes('audit') || lower.includes('finance')) {
    return {
      bg: 'bg-emerald-50',
      text: 'text-emerald-700',
      border: 'border-emerald-200',
      ring: 'ring-emerald-500/20',
    };
  }
  if (lower.includes('branch') || lower.includes('manager') || lower.includes('director')) {
    return {
      bg: 'bg-amber-50',
      text: 'text-amber-800',
      border: 'border-amber-200',
      ring: 'ring-amber-500/20',
    };
  }
  return {
    bg: 'bg-slate-50',
    text: 'text-slate-700',
    border: 'border-slate-200',
    ring: 'ring-slate-400/20',
  };
}
