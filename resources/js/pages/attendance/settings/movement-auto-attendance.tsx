import { useMemo, useState } from 'react';
import { router } from '@inertiajs/react';
import {
  Briefcase,
  Building,
  Edit,
  Layers,
  Plus,
  Search,
  ShieldCheck,
  Trash2,
  User,
} from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Checkbox } from '@/components/ui/checkbox';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';

export interface MovementAttendanceEmployee {
  id: number;
  employee_code: string;
  name: string;
  name_bn?: string | null;
  pin?: string | null;
  branch_name?: string | null;
  designation: string | null;
  default_reason: string | null;
  override: boolean | null;
}

export interface MovementAttendanceRuleItem {
  id: number;
  key: string;
  scope_type: 'branch' | 'project' | 'department' | 'employee';
  scope_id: number;
  name: string;
  code?: string | null;
  designation?: string | null;
  branch_name?: string | null;
  is_enabled: boolean;
  affected_count: number;
  default_note: string;
}

export interface MovementAttendanceScopeOption {
  id: number;
  name: string;
  code?: string | null;
  is_head_office?: boolean;
  staff_count: number;
}

export interface MovementAutoAttendanceData {
  defaults: {
    head_office_count: number;
    rm_zm_count: number;
    total_default_enabled: number;
    total_active_employees: number;
  };
  rules: MovementAttendanceRuleItem[];
  branches: MovementAttendanceScopeOption[];
  projects: MovementAttendanceScopeOption[];
  departments: MovementAttendanceScopeOption[];
}

interface Props {
  employees: MovementAttendanceEmployee[];
  data?: MovementAutoAttendanceData;
}

type ScopeTab = 'branch' | 'project' | 'department' | 'employee';

const SCOPE_META: Record<ScopeTab, { label: string; badgeClass: string; Icon: typeof Building }> = {
  branch: {
    label: 'Branch',
    badgeClass: 'bg-sky-50 text-sky-700 border-sky-200',
    Icon: Building,
  },
  project: {
    label: 'Project',
    badgeClass: 'bg-indigo-50 text-indigo-700 border-indigo-200',
    Icon: Briefcase,
  },
  department: {
    label: 'Department',
    badgeClass: 'bg-violet-50 text-violet-700 border-violet-200',
    Icon: Layers,
  },
  employee: {
    label: 'Employee',
    badgeClass: 'bg-emerald-50 text-emerald-700 border-emerald-200',
    Icon: User,
  },
};

export default function MovementAutoAttendance({ employees, data }: Props) {
  const defaults = data?.defaults ?? {
    head_office_count: 0,
    rm_zm_count: 0,
    total_default_enabled: 0,
    total_active_employees: employees.length,
  };
  const rules = data?.rules ?? [];
  const branches = data?.branches ?? [];
  const projects = data?.projects ?? [];
  const departments = data?.departments ?? [];

  const [listSearch, setListSearch] = useState('');
  const [scopeFilter, setScopeFilter] = useState<'all' | ScopeTab>('all');
  const [modalOpen, setModalOpen] = useState(false);
  const [activeTab, setActiveTab] = useState<ScopeTab>('branch');

  // Group rule form state (Branch / Project / Department)
  const [scopeSearch, setScopeSearch] = useState('');
  const [selectedScopeIds, setSelectedScopeIds] = useState<number[]>([]);
  const [groupEnabled, setGroupEnabled] = useState<boolean>(true);

  // Employee form state
  const [empSearch, setEmpSearch] = useState('');
  const [selectedEmpId, setSelectedEmpId] = useState('');
  const [empMode, setEmpMode] = useState<'default' | 'enabled' | 'disabled'>('enabled');

  const [saving, setSaving] = useState(false);
  const [deletingKey, setDeletingKey] = useState<string | null>(null);
  const [feedback, setFeedback] = useState('');

  const counts = useMemo(() => {
    const c = { branch: 0, project: 0, department: 0, employee: 0 };
    for (const r of rules) {
      c[r.scope_type] += 1;
    }
    return c;
  }, [rules]);

  const existingRuleMap = useMemo(() => {
    const map = new Map<string, boolean>();
    for (const r of rules) {
      map.set(`${r.scope_type}-${r.scope_id}`, r.is_enabled);
    }
    return map;
  }, [rules]);

  const filteredRules = useMemo(() => {
    const q = listSearch.trim().toLowerCase();
    return rules.filter((r) => {
      if (scopeFilter !== 'all' && r.scope_type !== scopeFilter) return false;
      if (!q) return true;
      return [r.name, r.code, r.designation, r.branch_name, r.scope_type]
        .filter(Boolean)
        .join(' ')
        .toLowerCase()
        .includes(q);
    });
  }, [rules, scopeFilter, listSearch]);

  const currentScopeOptions = useMemo(() => {
    const list =
      activeTab === 'branch'
        ? branches
        : activeTab === 'project'
          ? projects
          : activeTab === 'department'
            ? departments
            : [];
    const q = scopeSearch.trim().toLowerCase();
    if (!q) return list;
    return list.filter((item) =>
      [item.name, item.code].filter(Boolean).join(' ').toLowerCase().includes(q)
    );
  }, [activeTab, branches, projects, departments, scopeSearch]);

  const filteredEmployees = useMemo(() => {
    const q = empSearch.trim().toLowerCase();
    if (!q) return employees;
    return employees.filter((item) =>
      [item.name, item.name_bn, item.pin, item.employee_code, item.branch_name, item.designation]
        .filter(Boolean)
        .join(' ')
        .toLowerCase()
        .includes(q)
    );
  }, [employees, empSearch]);

  const selectedEmployee = employees.find((item) => String(item.id) === selectedEmpId);

  const openAddModal = (tab: ScopeTab = 'branch') => {
    setActiveTab(tab);
    setScopeSearch('');
    setSelectedScopeIds([]);
    setGroupEnabled(true);
    setEmpSearch('');
    setSelectedEmpId('');
    setEmpMode('enabled');
    setFeedback('');
    setModalOpen(true);
  };

  const openEditModal = (rule: MovementAttendanceRuleItem) => {
    setFeedback('');
    setActiveTab(rule.scope_type);
    if (rule.scope_type === 'employee') {
      setEmpSearch('');
      setSelectedEmpId(String(rule.scope_id));
      setEmpMode(rule.is_enabled ? 'enabled' : 'disabled');
    } else {
      setScopeSearch('');
      setSelectedScopeIds([rule.scope_id]);
      setGroupEnabled(rule.is_enabled);
    }
    setModalOpen(true);
  };

  const toggleScopeId = (id: number) => {
    setSelectedScopeIds((prev) =>
      prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id]
    );
  };

  const handleSaveGroupRules = () => {
    if (activeTab === 'employee' || selectedScopeIds.length === 0 || saving) return;
    setSaving(true);
    setFeedback('');
    router.post(
      '/attendance/settings/movement-auto-attendance/rules',
      {
        scope_type: activeTab,
        scope_ids: selectedScopeIds,
        is_enabled: groupEnabled,
      },
      {
        preserveScroll: true,
        onSuccess: () => {
          setModalOpen(false);
          setSelectedScopeIds([]);
        },
        onError: (errors) => {
          setFeedback(Object.values(errors).join(' ') || 'Could not save rule.');
        },
        onFinish: () => setSaving(false),
      }
    );
  };

  const handleSaveEmployeeRule = () => {
    if (!selectedEmployee || saving) return;
    setSaving(true);
    setFeedback('');
    router.put(
      `/attendance/settings/movement-auto-attendance/${selectedEmployee.id}`,
      { mode: empMode },
      {
        preserveScroll: true,
        onSuccess: () => {
          setModalOpen(false);
        },
        onError: (errors) => {
          setFeedback(Object.values(errors).join(' ') || 'Could not save assignment.');
        },
        onFinish: () => setSaving(false),
      }
    );
  };

  const handleDeleteRule = (rule: MovementAttendanceRuleItem) => {
    if (deletingKey) return;
    setDeletingKey(rule.key);
    if (rule.scope_type === 'employee') {
      router.put(
        `/attendance/settings/movement-auto-attendance/${rule.scope_id}`,
        { mode: 'default' },
        {
          preserveScroll: true,
          onFinish: () => setDeletingKey(null),
        }
      );
    } else {
      router.delete(`/attendance/settings/movement-auto-attendance/rules/${rule.id}`, {
        preserveScroll: true,
        onFinish: () => setDeletingKey(null),
      });
    }
  };

  return (
    <>
      <Card className="mb-6 shadow-sm border-slate-200 rounded-xl overflow-hidden bg-white">
        <CardHeader className="pb-3 border-b border-slate-100 bg-slate-50/50">
          <div className="flex flex-col gap-3">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-start gap-2.5">
                <div className="p-2 bg-emerald-50 text-emerald-700 rounded-lg border border-emerald-200/80 shrink-0">
                  <ShieldCheck className="w-5 h-5 text-emerald-600" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold text-slate-800">
                    Movement Auto Attendance (মুভমেন্ট অটো হাজিরা)
                  </CardTitle>
                  <CardDescription className="text-xs text-slate-500 mt-0.5">
                    Official movements automatically record Check-in &amp; Check-out for eligible staff. Applies to new movements.
                  </CardDescription>
                </div>
              </div>
              <Button
                type="button"
                size="sm"
                onClick={() => openAddModal('branch')}
                className="h-8 text-xs bg-emerald-600 hover:bg-emerald-700 text-white font-medium px-3"
              >
                <Plus className="mr-1.5 h-3.5 w-3.5" />
                Add / Assign
              </Button>
            </div>

            {/* Default Policy Summary Bar */}
            <div className="rounded-lg border border-emerald-200/70 bg-emerald-50/50 px-3 py-2 flex flex-wrap items-center justify-between gap-2 text-xs">
              <div className="flex flex-wrap items-center gap-2 text-slate-700">
                <Badge variant="outline" className="bg-emerald-100/80 text-emerald-800 border-emerald-300 text-[10px] font-semibold">
                  Default Policy
                </Badge>
                <span>
                  <strong>Enabled:</strong> Head Office ({defaults.head_office_count}) &middot; Regional / Zonal Managers ({defaults.rm_zm_count})
                </span>
                <span className="text-slate-400">|</span>
                <span className="text-slate-600">
                  <strong>Disabled:</strong> Branch staff below RM
                </span>
              </div>
              <span className="text-[11px] text-slate-500">
                Priority: Employee &gt; Department &gt; Project &gt; Branch &gt; Default
              </span>
            </div>

            {/* Filter & Search Bar */}
            <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
              <div className="flex flex-wrap items-center gap-1.5">
                {(
                  [
                    { key: 'all', label: `All (${rules.length})` },
                    { key: 'branch', label: `Branches (${counts.branch})` },
                    { key: 'project', label: `Projects (${counts.project})` },
                    { key: 'department', label: `Departments (${counts.department})` },
                    { key: 'employee', label: `Employees (${counts.employee})` },
                  ] as const
                ).map((item) => (
                  <button
                    key={item.key}
                    type="button"
                    onClick={() => setScopeFilter(item.key)}
                    className={`px-2.5 py-1 rounded-md text-[11px] font-medium border transition-colors ${
                      scopeFilter === item.key
                        ? 'bg-slate-800 text-white border-slate-800'
                        : 'bg-white text-slate-600 border-slate-200 hover:bg-slate-50'
                    }`}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
              <div className="relative w-full sm:w-64">
                <Search className="w-3.5 h-3.5 text-slate-400 absolute left-2.5 top-1/2 -translate-y-1/2" />
                <Input
                  value={listSearch}
                  onChange={(e) => setListSearch(e.target.value)}
                  placeholder="Search branch, project, dept, staff..."
                  className="h-8 pl-8 text-xs"
                />
              </div>
            </div>
          </div>
        </CardHeader>

        <CardContent className="p-0">
          <div className="overflow-x-auto max-h-[340px] overflow-y-auto">
            <Table>
              <TableHeader>
                <TableRow className="bg-slate-50/80 border-b border-slate-200 sticky top-0 z-10 backdrop-blur">
                  <TableHead className="h-9 pl-4 text-[10px] font-semibold uppercase tracking-wider text-slate-700">Scope</TableHead>
                  <TableHead className="h-9 text-[10px] font-semibold uppercase tracking-wider text-slate-700">Name</TableHead>
                  <TableHead className="h-9 text-[10px] font-semibold uppercase tracking-wider text-slate-700">Auto Attendance</TableHead>
                  <TableHead className="h-9 text-[10px] font-semibold uppercase tracking-wider text-slate-700">Coverage / Default</TableHead>
                  <TableHead className="h-9 pr-4 text-right text-[10px] font-semibold uppercase tracking-wider text-slate-700">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {filteredRules.length === 0 ? (
                  <TableRow>
                    <TableCell colSpan={5} className="py-10 text-center text-xs text-slate-400">
                      {rules.length === 0
                        ? 'No custom rules added yet. System default applies (Head Office, RM & ZM enabled). Click "Add / Assign" to configure Branch, Project, Department, or Employee rules.'
                        : 'No rules match your current filter.'}
                    </TableCell>
                  </TableRow>
                ) : (
                  filteredRules.map((rule) => {
                    const meta = SCOPE_META[rule.scope_type];
                    const Icon = meta.Icon;
                    return (
                      <TableRow key={rule.key} className="border-b border-slate-100 hover:bg-slate-50">
                        <TableCell className="py-2.5 pl-4">
                          <Badge variant="outline" className={`${meta.badgeClass} text-[10px] font-medium gap-1`}>
                            <Icon className="h-3 w-3" />
                            {meta.label}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-xs">
                          <div className="font-semibold text-slate-800">
                            {rule.name}
                            {rule.code && (
                              <span className="text-[10px] text-slate-400 font-normal ml-1.5">
                                ({rule.code})
                              </span>
                            )}
                          </div>
                          {(rule.designation || rule.branch_name) && (
                            <div className="text-[11px] text-slate-500">
                              {[rule.designation, rule.branch_name].filter(Boolean).join(' · ')}
                            </div>
                          )}
                        </TableCell>
                        <TableCell className="text-xs">
                          <Badge
                            variant="outline"
                            className={
                              rule.is_enabled
                                ? 'bg-emerald-50 text-emerald-700 border-emerald-200 text-[10px]'
                                : 'bg-rose-50 text-rose-700 border-rose-200 text-[10px]'
                            }
                          >
                            {rule.is_enabled ? 'Enabled' : 'Disabled'}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-xs text-slate-600">
                          <div>
                            {rule.scope_type === 'employee'
                              ? rule.default_note
                              : `${rule.affected_count} active staff`}
                          </div>
                          {rule.scope_type !== 'employee' && (
                            <div className="text-[10px] text-slate-400">{rule.default_note}</div>
                          )}
                        </TableCell>
                        <TableCell className="pr-4 text-right space-x-1 whitespace-nowrap">
                          <Button
                            type="button"
                            variant="ghost"
                            size="sm"
                            onClick={() => openEditModal(rule)}
                            className="h-7 text-xs text-slate-700 hover:bg-slate-100 px-2"
                          >
                            <Edit className="h-3.5 w-3.5 mr-1" />
                            Edit
                          </Button>
                          <Button
                            type="button"
                            variant="ghost"
                            size="sm"
                            disabled={deletingKey === rule.key}
                            onClick={() => handleDeleteRule(rule)}
                            className="h-7 text-xs text-rose-600 hover:bg-rose-50 px-2"
                            title={rule.scope_type === 'employee' ? 'Reset to Default' : 'Remove Rule'}
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </Button>
                        </TableCell>
                      </TableRow>
                    );
                  })
                )}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>

      {/* Add / Edit Rule Modal */}
      <Dialog open={modalOpen} onOpenChange={setModalOpen}>
        <DialogContent className="sm:max-w-xl max-h-[90vh] overflow-hidden flex flex-col p-0">
          <DialogHeader className="p-5 pb-3 border-b border-slate-100">
            <DialogTitle className="text-base font-bold text-slate-900">
              Assign Movement Auto Attendance
            </DialogTitle>
            <DialogDescription className="text-xs text-slate-500 mt-0.5">
              Assign auto-attendance rules by Branch, Project, Department, or Individual Employee.
            </DialogDescription>
          </DialogHeader>

          <div className="p-5 overflow-y-auto flex-1 space-y-4">
            <Tabs
              value={activeTab}
              onValueChange={(val) => {
                setActiveTab(val as ScopeTab);
                setSelectedScopeIds([]);
                setScopeSearch('');
                setFeedback('');
              }}
            >
              <TabsList className="grid grid-cols-4 w-full">
                <TabsTrigger value="branch" className="text-xs">Branch</TabsTrigger>
                <TabsTrigger value="project" className="text-xs">Project</TabsTrigger>
                <TabsTrigger value="department" className="text-xs">Department</TabsTrigger>
                <TabsTrigger value="employee" className="text-xs">Employee</TabsTrigger>
              </TabsList>

              {(['branch', 'project', 'department'] as const).map((tab) => (
                <TabsContent key={tab} value={tab} className="space-y-3 mt-4">
                  <div className="flex items-center justify-between gap-2">
                    <Label className="text-xs font-semibold text-slate-700 capitalize">
                      Select {tab}(s)
                    </Label>
                    <span className="text-[11px] text-slate-500">
                      {selectedScopeIds.length} selected
                    </span>
                  </div>

                  <div className="relative">
                    <Search className="w-3.5 h-3.5 text-slate-400 absolute left-2.5 top-1/2 -translate-y-1/2" />
                    <Input
                      value={scopeSearch}
                      onChange={(e) => setScopeSearch(e.target.value)}
                      placeholder={`Search ${tab}...`}
                      className="h-9 pl-8 text-xs"
                    />
                  </div>

                  <div className="border border-slate-200 rounded-lg max-h-52 overflow-y-auto divide-y divide-slate-100">
                    {currentScopeOptions.length === 0 ? (
                      <div className="p-6 text-center text-xs text-slate-400">
                        No matching {tab}s found.
                      </div>
                    ) : (
                      currentScopeOptions.map((item) => {
                        const checked = selectedScopeIds.includes(item.id);
                        const existing = existingRuleMap.get(`${tab}-${item.id}`);
                        return (
                          <label
                            key={item.id}
                            className="flex items-center justify-between gap-3 px-3 py-2 hover:bg-slate-50 cursor-pointer text-xs"
                          >
                            <div className="flex items-center gap-2.5 min-w-0">
                              <Checkbox
                                checked={checked}
                                onCheckedChange={() => toggleScopeId(item.id)}
                              />
                              <div className="truncate">
                                <span className="font-medium text-slate-800">{item.name}</span>
                                {item.code && (
                                  <span className="text-[10px] text-slate-400 ml-1">({item.code})</span>
                                )}
                                {item.is_head_office && (
                                  <Badge variant="outline" className="ml-1.5 text-[9px] bg-emerald-50 text-emerald-700 border-emerald-200">
                                    Head Office
                                  </Badge>
                                )}
                              </div>
                            </div>
                            <div className="flex items-center gap-2 shrink-0">
                              {existing !== undefined && (
                                <Badge
                                  variant="outline"
                                  className={`text-[9px] ${
                                    existing
                                      ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                                      : 'bg-rose-50 text-rose-700 border-rose-200'
                                  }`}
                                >
                                  Currently {existing ? 'On' : 'Off'}
                                </Badge>
                              )}
                              <span className="text-[11px] text-slate-500">{item.staff_count} staff</span>
                            </div>
                          </label>
                        );
                      })
                    )}
                  </div>

                  <div className="space-y-1.5 pt-1">
                    <Label className="text-xs font-semibold text-slate-700">Rule for new movements</Label>
                    <div className="grid grid-cols-2 gap-2">
                      <button
                        type="button"
                        onClick={() => setGroupEnabled(true)}
                        className={`px-3 py-2 rounded-lg border text-xs font-medium text-left transition-colors ${
                          groupEnabled
                            ? 'border-emerald-500 bg-emerald-50 text-emerald-800'
                            : 'border-slate-200 bg-white text-slate-600 hover:bg-slate-50'
                        }`}
                      >
                        Enable Auto Attendance
                      </button>
                      <button
                        type="button"
                        onClick={() => setGroupEnabled(false)}
                        className={`px-3 py-2 rounded-lg border text-xs font-medium text-left transition-colors ${
                          !groupEnabled
                            ? 'border-rose-500 bg-rose-50 text-rose-800'
                            : 'border-slate-200 bg-white text-slate-600 hover:bg-slate-50'
                        }`}
                      >
                        Disable Auto Attendance
                      </button>
                    </div>
                  </div>
                </TabsContent>
              ))}

              <TabsContent value="employee" className="space-y-3 mt-4">
                <div className="space-y-1.5">
                  <Label htmlFor="modal-emp-search" className="text-xs font-semibold text-slate-700">
                    Find employee
                  </Label>
                  <div className="relative">
                    <Search className="w-3.5 h-3.5 text-slate-400 absolute left-2.5 top-1/2 -translate-y-1/2" />
                    <Input
                      id="modal-emp-search"
                      value={empSearch}
                      onChange={(e) => {
                        setEmpSearch(e.target.value);
                        setSelectedEmpId('');
                      }}
                      placeholder="Name, PIN or employee ID"
                      className="h-9 pl-8 text-xs"
                    />
                  </div>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="modal-emp-select" className="text-xs font-semibold text-slate-700">
                    Employee
                  </Label>
                  <select
                    id="modal-emp-select"
                    value={selectedEmpId}
                    onChange={(e) => {
                      setSelectedEmpId(e.target.value);
                      const found = filteredEmployees.find((item) => String(item.id) === e.target.value);
                      setEmpMode(
                        found?.override == null ? 'enabled' : found.override ? 'enabled' : 'disabled'
                      );
                    }}
                    className="h-9 w-full rounded-md border border-input bg-background px-3 text-xs"
                  >
                    <option value="">
                      {filteredEmployees.length ? '-- Select employee --' : 'No matching employees'}
                    </option>
                    {filteredEmployees.map((item) => (
                      <option key={item.id} value={item.id}>
                        {item.name} · {item.pin || item.employee_code} · {item.branch_name || 'No Branch'}
                      </option>
                    ))}
                  </select>
                </div>

                {selectedEmployee && (
                  <div className="rounded-lg border border-slate-200 bg-slate-50 p-3 space-y-2 text-xs">
                    <div className="font-semibold text-slate-800">
                      {[selectedEmployee.designation, selectedEmployee.branch_name].filter(Boolean).join(' · ')}
                    </div>
                    <div className="text-slate-600">
                      System Default:{' '}
                      <strong>
                        {selectedEmployee.default_reason
                          ? `Enabled (${selectedEmployee.default_reason})`
                          : 'Disabled (Branch staff below RM)'}
                      </strong>
                    </div>
                    <div className="space-y-1.5 pt-1">
                      <Label htmlFor="modal-emp-mode" className="text-xs font-semibold text-slate-700">
                        Rule for new movements
                      </Label>
                      <select
                        id="modal-emp-mode"
                        value={empMode}
                        onChange={(e) => setEmpMode(e.target.value as 'default' | 'enabled' | 'disabled')}
                        className="h-9 w-full rounded-md border border-input bg-background px-3 text-xs"
                      >
                        <option value="enabled">Enable for this employee</option>
                        <option value="disabled">Disable for this employee</option>
                        <option value="default">
                          Use default ({selectedEmployee.default_reason ? 'enabled' : 'disabled'})
                        </option>
                      </select>
                    </div>
                  </div>
                )}
              </TabsContent>
            </Tabs>

            {feedback && (
              <p role="alert" className="text-xs text-rose-600 font-medium">
                {feedback}
              </p>
            )}
          </div>

          <DialogFooter className="p-4 border-t border-slate-100 bg-slate-50/50 gap-2">
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() => setModalOpen(false)}
              disabled={saving}
              className="h-8 text-xs"
            >
              Cancel
            </Button>
            {activeTab === 'employee' ? (
              <Button
                type="button"
                size="sm"
                disabled={!selectedEmployee || saving}
                onClick={handleSaveEmployeeRule}
                className="h-8 text-xs bg-emerald-600 hover:bg-emerald-700 text-white"
              >
                {saving ? 'Saving…' : 'Save Assignment'}
              </Button>
            ) : (
              <Button
                type="button"
                size="sm"
                disabled={selectedScopeIds.length === 0 || saving}
                onClick={handleSaveGroupRules}
                className="h-8 text-xs bg-emerald-600 hover:bg-emerald-700 text-white"
              >
                {saving ? 'Saving…' : `Save ${selectedScopeIds.length || ''} Rule(s)`}
              </Button>
            )}
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  );
}
