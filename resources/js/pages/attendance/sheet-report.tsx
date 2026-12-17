import {
    PayrollBranchSelect,
    PayrollComboField,
    PayrollField,
} from '@/components/payroll/PayrollFilterGrid';
import { PayrollPage, PayrollPageHeader, PayrollSectionCard } from '@/components/payroll/PayrollPageShell';
import { PayrollReportDocumentHeader } from '@/components/payroll/PayrollReportDocumentHeader';
import { PayrollReportSignatureSection } from '@/components/payroll/PayrollReportSignatureSection';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Checkbox } from '@/components/ui/checkbox';
import { Input } from '@/components/ui/input';
import Layout from '@/layouts/AdminLayout';
import { Head, router } from '@inertiajs/react';
import { differenceInDays, format, parseISO } from 'date-fns';
import {
    AlertTriangle,
    ArrowLeft,
    ChevronDown,
    ChevronRight,
    Download,
    FileSpreadsheet,
    Filter,
    Printer,
    RotateCcw,
    Search,
    X,
} from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';

interface Department {
    id: number;
    name: string;
}

interface Branch {
    id: number;
    name: string;
    branch_code?: string | null;
    is_head_office?: boolean;
}

interface SignatureBlock {
    label: string;
    department: string;
}

interface MovementItem {
    type: string;
    purpose: string;
    destination: string;
    from: string;
    to: string;
    status: string;
}

interface AttendanceRow {
    id: number;
    employee_name: string;
    employee_id: string;
    designation: string;
    department: string;
    branch: string;
    check_in: string | null;
    check_out: string | null;
    status: string;
    device: string;
    movements: MovementItem[];
    auto_remarks: string | null;
    remarks: string | null;
}

interface DaySection {
    date: string;
    date_label: string;
    is_weekend: boolean;
    is_holiday: boolean;
    holiday_title?: string | null;
    holiday_description?: string | null;
    stats: {
        present: number;
        absent: number;
        late: number;
        movements: number;
    };
    rows: AttendanceRow[];
}

interface ReportData {
    summary: {
        total_days: number;
        total_working_days: number;
        total_weekends: number;
        total_holidays: number;
        total_employees: number;
        total_attendance_records: number;
        total_movements: number;
        overall_stats: Record<string, number>;
        branch_name?: string | null;
        department_name?: string | null;
        excluded_departments?: string[];
        date_range_formatted: string;
    };
    days: DaySection[];
}

interface AttendanceSheetReportProps {
    branches: Branch[];
    departments: Department[];
    filters: {
        start_date?: string;
        end_date?: string;
        branch_id?: string;
        department_id?: string;
        excluded_departments?: string[];
    };
    startDate: string;
    endDate: string;
    generated?: boolean;
    reportData?: ReportData | null;
    error?: string | null;
    companyName?: string;
    companyAddress?: string;
    signatureBlocks?: SignatureBlock[];
    exportUrls?: {
        print: string;
        pdf: string;
        excel: string;
    };
    userPermissions: {
        canExportPdf: boolean;
    };
}

function statusClass(status: string): string {
    switch (status) {
        case 'present':
            return 'text-emerald-700 font-semibold';
        case 'absent':
            return 'text-rose-700 font-semibold';
        case 'late':
            return 'text-orange-700 font-semibold';
        case 'half_day':
            return 'text-amber-700 font-semibold';
        case 'leave':
            return 'text-blue-700 font-semibold';
        default:
            return 'text-slate-700 font-semibold';
    }
}

export default function AttendanceSheetReport({
    branches,
    departments,
    filters,
    startDate,
    endDate,
    generated = false,
    reportData = null,
    error = null,
    companyName = 'MOUSUMI',
    companyAddress = '',
    signatureBlocks = [],
    exportUrls,
    userPermissions,
}: AttendanceSheetReportProps) {
    const [branchId, setBranchId] = useState(filters.branch_id ? String(filters.branch_id) : '');
    const [departmentId, setDepartmentId] = useState(filters.department_id ? String(filters.department_id) : '');
    const [excludedDepartments, setExcludedDepartments] = useState<string[]>(
        (filters.excluded_departments || []).map(String),
    );
    const [fromDate, setFromDate] = useState(filters.start_date || startDate);
    const [toDate, setToDate] = useState(filters.end_date || endDate);
    const [previewSearch, setPreviewSearch] = useState('');
    const [expandedDates, setExpandedDates] = useState<Record<string, boolean>>({});

    useEffect(() => {
        if (!reportData?.days) return;
        const initial: Record<string, boolean> = {};
        let opened = 0;
        for (const day of reportData.days) {
            if (day.rows.length > 0 && opened < 2) {
                initial[day.date] = true;
                opened++;
            } else {
                initial[day.date] = false;
            }
        }
        setExpandedDates(initial);
    }, [reportData]);

    const normalizedSearch = previewSearch.trim().toLowerCase();

    const filteredDays = useMemo(() => {
        if (!reportData?.days) return [];
        if (!normalizedSearch) return reportData.days;
        return reportData.days
            .map((day) => ({
                ...day,
                rows: day.rows.filter(
                    (row) =>
                        row.employee_name.toLowerCase().includes(normalizedSearch) ||
                        row.employee_id.toLowerCase().includes(normalizedSearch) ||
                        row.department.toLowerCase().includes(normalizedSearch) ||
                        row.designation.toLowerCase().includes(normalizedSearch) ||
                        row.status.toLowerCase().includes(normalizedSearch),
                ),
            }))
            .filter((day) => day.rows.length > 0);
    }, [reportData, normalizedSearch]);

    const allExpanded = useMemo(() => {
        if (filteredDays.length === 0) return false;
        return filteredDays.every((d) => expandedDates[d.date]);
    }, [filteredDays, expandedDates]);

    const toggleExpandAll = () => {
        const nextVal = !allExpanded;
        const next: Record<string, boolean> = {};
        for (const d of filteredDays) {
            next[d.date] = nextVal;
        }
        setExpandedDates((prev) => ({ ...prev, ...next }));
    };

    const daysDifference = useMemo(() => {
        if (!fromDate || !toDate) return 0;
        return differenceInDays(parseISO(toDate), parseISO(fromDate));
    }, [fromDate, toDate]);

    const departmentItems = useMemo(
        () => [
            { value: 'all', label: 'All Departments' },
            ...departments.map((department) => ({
                value: department.id.toString(),
                label: department.name,
            })),
        ],
        [departments],
    );

    const showExcludeOptions = !departmentId || departmentId === 'all';
    const includedCount = departments.length - excludedDepartments.length;
    const allDepartmentsExcluded =
        showExcludeOptions && excludedDepartments.length === departments.length && departments.length > 0;

    const handleDepartmentExclusion = (deptId: string, isExcluded: boolean) => {
        setExcludedDepartments((prev) =>
            isExcluded ? [...prev, deptId] : prev.filter((id) => id !== deptId),
        );
    };

    const getDepartmentName = (deptId: string) => {
        const dept = departments.find((d) => d.id.toString() === deptId);
        return dept ? dept.name : `Dept #${deptId}`;
    };

    const resetFilters = () => {
        const today = new Date();
        const weekAgo = new Date();
        weekAgo.setDate(today.getDate() - 7);
        setBranchId('');
        setDepartmentId('');
        setExcludedDepartments([]);
        setFromDate(format(weekAgo, 'yyyy-MM-dd'));
        setToDate(format(today, 'yyyy-MM-dd'));
    };

    const buildQueryParams = () => {
        const params: Record<string, string | string[]> = {
            start_date: fromDate,
            end_date: toDate,
            generate: '1',
        };
        if (branchId && branchId !== 'all') {
            params.branch_id = branchId;
        }
        if (departmentId && departmentId !== 'all') {
            params.department_id = departmentId;
        } else if (excludedDepartments.length > 0) {
            params.excluded_departments = excludedDepartments;
        }
        return params;
    };

    const generateReport = () => {
        router.get(route('attendance.sheet-report'), buildQueryParams(), {
            preserveState: true,
            preserveScroll: true,
        });
    };

    const summary = reportData?.summary;
    const overall = summary?.overall_stats ?? {};
    const periodLabel = summary?.date_range_formatted || `${fromDate} to ${toDate}`;

    return (
        <Layout>
            <Head title="Attendance Sheet Report" />
            <PayrollPage>
                <PayrollPageHeader
                    title="Attendance Sheet Report"
                    description="Generate date-range attendance sheet with movement details, print, PDF, and Excel export."
                >
                    <Button variant="outline" size="sm" onClick={() => router.get(route('attendance.index'))}>
                        <ArrowLeft className="mr-2 h-4 w-4" /> Back to Attendance
                    </Button>
                </PayrollPageHeader>

                <PayrollSectionCard title="Filters" description="Select date range and filters, then click Generate.">
                    <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6 items-end">
                        <PayrollField label="Start Date">
                            <Input
                                type="date"
                                className="h-8.5 bg-white text-xs"
                                value={fromDate}
                                onChange={(e) => setFromDate(e.target.value)}
                            />
                        </PayrollField>

                        <PayrollField label="End Date">
                            <Input
                                type="date"
                                className="h-8.5 bg-white text-xs"
                                value={toDate}
                                onChange={(e) => setToDate(e.target.value)}
                            />
                        </PayrollField>

                        {branches.length > 0 && (
                            <PayrollBranchSelect
                                value={branchId}
                                onChange={setBranchId}
                                branches={branches}
                                allowAll
                                allLabel="All branches"
                            />
                        )}

                        {departments.length > 0 && (
                            <PayrollComboField
                                label="Department"
                                value={departmentId || 'all'}
                                onChange={(value) => {
                                    setDepartmentId(value ?? '');
                                    if (value && value !== 'all') {
                                        setExcludedDepartments([]);
                                    }
                                }}
                                items={departmentItems}
                                placeholder="All departments"
                            />
                        )}

                        <div className="flex items-end gap-2 col-span-2 sm:col-span-1 lg:col-span-2">
                            <Button
                                type="button"
                                onClick={generateReport}
                                disabled={allDepartmentsExcluded || !fromDate || !toDate}
                                size="sm"
                                className="h-8.5 flex-1 bg-emerald-600 font-semibold text-white shadow-xs hover:bg-emerald-700 cursor-pointer"
                            >
                                <Search className="mr-1.5 h-3.5 w-3.5 shrink-0" />
                                Generate
                            </Button>
                            <Button type="button" variant="outline" size="sm" onClick={resetFilters} className="h-8.5">
                                <RotateCcw className="h-3.5 w-3.5" />
                            </Button>
                        </div>
                    </div>

                    {showExcludeOptions && departments.length > 1 && (
                        <div className="mt-4 rounded-lg border border-slate-200 bg-slate-50/70 p-3">
                            <div className="flex flex-wrap items-center justify-between gap-2 mb-2.5">
                                <div className="flex items-center gap-2">
                                    <Filter className="h-3.5 w-3.5 text-slate-600" />
                                    <span className="text-xs font-semibold text-slate-800">
                                        Exclude Departments ({includedCount} of {departments.length} included)
                                    </span>
                                </div>
                                {excludedDepartments.length > 0 && (
                                    <Button
                                        type="button"
                                        variant="ghost"
                                        size="sm"
                                        onClick={() => setExcludedDepartments([])}
                                        className="h-6 text-xs text-slate-600 hover:text-slate-900"
                                    >
                                        Reset Exclusions
                                    </Button>
                                )}
                            </div>

                            {excludedDepartments.length > 0 && (
                                <div className="mb-2.5 flex flex-wrap items-center gap-1.5">
                                    <span className="text-xs font-medium text-slate-500 mr-1">Excluded:</span>
                                    {excludedDepartments.map((deptId) => (
                                        <Badge
                                            key={deptId}
                                            variant="secondary"
                                            className="bg-red-50 text-red-700 border border-red-200 gap-1 pl-2 pr-1 py-0.5 text-xs font-medium"
                                        >
                                            {getDepartmentName(deptId)}
                                            <button
                                                type="button"
                                                onClick={() =>
                                                    setExcludedDepartments((prev) => prev.filter((id) => id !== deptId))
                                                }
                                                className="rounded-full p-0.5 hover:bg-red-200 text-red-600"
                                            >
                                                <X className="h-3 w-3" />
                                            </button>
                                        </Badge>
                                    ))}
                                </div>
                            )}

                            <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-2 max-h-40 overflow-y-auto pr-1">
                                {departments.map((dept) => {
                                    const deptStrId = dept.id.toString();
                                    const isExcluded = excludedDepartments.includes(deptStrId);
                                    return (
                                        <label
                                            key={dept.id}
                                            htmlFor={`exclude-${dept.id}`}
                                            className={`flex items-center gap-2 p-1.5 rounded-md border text-xs cursor-pointer select-none transition-colors ${
                                                isExcluded
                                                    ? 'border-red-300 bg-red-50/80 text-red-800 font-medium'
                                                    : 'border-slate-200 bg-white text-slate-700 hover:border-slate-300'
                                            }`}
                                        >
                                            <Checkbox
                                                id={`exclude-${dept.id}`}
                                                checked={isExcluded}
                                                onCheckedChange={(checked) =>
                                                    handleDepartmentExclusion(deptStrId, Boolean(checked))
                                                }
                                            />
                                            <span className={`truncate ${isExcluded ? 'line-through text-red-700' : ''}`}>
                                                {dept.name}
                                            </span>
                                        </label>
                                    );
                                })}
                            </div>

                            {allDepartmentsExcluded && (
                                <Alert className="mt-3 bg-red-50 border-red-200 py-2">
                                    <AlertTriangle className="h-4 w-4 text-red-600" />
                                    <AlertDescription className="text-xs text-red-800 ml-2">
                                        All departments are excluded. Deselect at least one department to generate the report.
                                    </AlertDescription>
                                </Alert>
                            )}
                        </div>
                    )}

                    {daysDifference > 31 && (
                        <p className="mt-2.5 text-xs text-amber-700">
                            Selected range is {daysDifference + 1} days. Larger ranges may take a few seconds to render.
                        </p>
                    )}
                </PayrollSectionCard>

                {generated && summary && !error && (
                    <div className="mt-3 rounded-xl border border-slate-200/90 bg-white p-2 shadow-2xs print:hidden">
                        <div className="flex w-full flex-wrap items-center gap-1.5 lg:flex-nowrap">
                            {[
                                { label: 'Total Days', value: summary.total_days, cls: 'border-slate-200 bg-slate-50/70 text-slate-900' },
                                { label: 'Working Days', value: summary.total_working_days, cls: 'border-slate-200 bg-slate-50/70 text-slate-900' },
                                { label: 'Records', value: summary.total_attendance_records, cls: 'border-slate-200 bg-slate-50/70 text-slate-900' },
                                { label: 'Present', value: overall.present ?? 0, cls: 'border-emerald-200 bg-emerald-50/60 text-emerald-900' },
                                { label: 'Late', value: overall.late ?? 0, cls: 'border-orange-200 bg-orange-50/60 text-orange-900' },
                                { label: 'Absent', value: overall.absent ?? 0, cls: 'border-rose-200 bg-rose-50/60 text-rose-900' },
                                { label: 'Leave', value: overall.leave ?? 0, cls: 'border-blue-200 bg-blue-50/60 text-blue-900' },
                                { label: 'Movements', value: summary.total_movements, cls: 'border-indigo-200 bg-indigo-50/60 text-indigo-900' },
                            ].map((item) => (
                                <div key={item.label} className={`flex-1 min-w-[85px] rounded-lg border px-2 py-1 text-center ${item.cls}`}>
                                    <p className="truncate text-[9.5px] font-bold uppercase tracking-tight opacity-75">
                                        {item.label}
                                    </p>
                                    <p className="truncate text-xs font-extrabold tabular-nums">{item.value}</p>
                                </div>
                            ))}
                        </div>
                    </div>
                )}

                {error && (
                    <Alert variant="destructive" className="mt-4">
                        <AlertTitle>Cannot generate report</AlertTitle>
                        <AlertDescription>{error}</AlertDescription>
                    </Alert>
                )}

                {generated && reportData && !error && (
                    <PayrollSectionCard
                        className="mt-4"
                        title="Preview"
                        description={`Period: ${periodLabel} · A4 landscape for print/PDF`}
                    >
                        <div className="mb-4 flex flex-wrap items-center justify-between gap-2 print:hidden">
                            <div className="flex flex-wrap gap-2">
                                {exportUrls?.print && (
                                    <Button
                                        type="button"
                                        variant="outline"
                                        size="sm"
                                        onClick={() => window.open(exportUrls.print, '_blank')}
                                    >
                                        <Printer className="mr-2 h-4 w-4" /> Print
                                    </Button>
                                )}
                                {userPermissions.canExportPdf && exportUrls?.pdf && (
                                    <Button asChild variant="outline" size="sm">
                                        <a href={exportUrls.pdf} target="_blank" rel="noreferrer">
                                            <Download className="mr-2 h-4 w-4" /> PDF
                                        </a>
                                    </Button>
                                )}
                                {userPermissions.canExportPdf && exportUrls?.excel && (
                                    <Button asChild variant="outline" size="sm">
                                        <a href={exportUrls.excel}>
                                            <FileSpreadsheet className="mr-2 h-4 w-4" /> Excel
                                        </a>
                                    </Button>
                                )}
                            </div>

                            <div className="flex items-center gap-2">
                                <div className="relative w-56">
                                    <Search className="pointer-events-none absolute left-2.5 top-2 h-3.5 w-3.5 text-slate-400" />
                                    <Input
                                        type="text"
                                        value={previewSearch}
                                        onChange={(e) => setPreviewSearch(e.target.value)}
                                        placeholder="Search employee / dept..."
                                        className="h-8 pl-8 text-xs bg-white"
                                    />
                                </div>
                                <Button type="button" variant="outline" size="sm" onClick={toggleExpandAll} className="h-8 text-xs">
                                    {allExpanded ? 'Collapse All' : 'Expand All'}
                                </Button>
                            </div>
                        </div>

                        <PayrollReportDocumentHeader
                            companyName={companyName}
                            companyAddress={companyAddress}
                            title="Daily Attendance Sheet Report with Movement Details"
                        />

                        <div className="mb-3 text-center text-xs text-slate-600">
                            <span>Period: {periodLabel}</span>
                            {summary?.branch_name && <span> · Branch: {summary.branch_name}</span>}
                            {summary?.department_name ? (
                                <span> · Department: {summary.department_name}</span>
                            ) : summary?.excluded_departments && summary.excluded_departments.length > 0 ? (
                                <span> · Excluded: {summary.excluded_departments.join(', ')}</span>
                            ) : null}
                        </div>

                        <div className="space-y-3">
                            {filteredDays.map((day) => {
                                const isOpen = normalizedSearch ? true : Boolean(expandedDates[day.date]);
                                return (
                                    <div key={day.date} className="rounded-md border border-slate-300 overflow-hidden">
                                        <button
                                            type="button"
                                            onClick={() =>
                                                setExpandedDates((prev) => ({ ...prev, [day.date]: !isOpen }))
                                            }
                                            className={`w-full flex flex-wrap items-center justify-between gap-2 px-3 py-2 text-xs font-semibold text-left transition-colors ${
                                                isOpen ? 'border-b border-slate-300' : ''
                                            } ${
                                                day.is_holiday
                                                    ? 'bg-blue-50 text-blue-900 hover:bg-blue-100/70'
                                                    : day.is_weekend
                                                      ? 'bg-amber-50 text-amber-900 hover:bg-amber-100/70'
                                                      : 'bg-slate-100 text-slate-800 hover:bg-slate-200/70'
                                            }`}
                                        >
                                            <div className="flex items-center gap-2">
                                                {isOpen ? (
                                                    <ChevronDown className="h-3.5 w-3.5 shrink-0" />
                                                ) : (
                                                    <ChevronRight className="h-3.5 w-3.5 shrink-0" />
                                                )}
                                                <span>{day.date_label}</span>
                                                <Badge variant="secondary" className="text-[10px]">
                                                    {day.rows.length} rows
                                                </Badge>
                                                {day.is_holiday && (
                                                    <Badge variant="outline" className="text-[10px] border-blue-400 text-blue-800">
                                                        Holiday: {day.holiday_title}
                                                    </Badge>
                                                )}
                                                {!day.is_holiday && day.is_weekend && (
                                                    <Badge variant="outline" className="text-[10px] border-amber-400 text-amber-800">
                                                        Weekend
                                                    </Badge>
                                                )}
                                            </div>
                                            <div className="text-[11px] font-normal text-slate-600">
                                                Present: {day.stats.present} | Absent: {day.stats.absent} | Late:{' '}
                                                {day.stats.late} | Movements: {day.stats.movements}
                                            </div>
                                        </button>

                                        {isOpen &&
                                            (day.rows.length > 0 ? (
                                        <div className="overflow-x-auto">
                                            <table className="w-full border-collapse text-xs">
                                                <thead>
                                                    <tr className="bg-slate-50 text-slate-700 border-b border-slate-300">
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-center w-10">SL</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-left">Employee</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-center w-24">Check In</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-center w-24">Check Out</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-center w-20">Status</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-center w-24">Device</th>
                                                        <th className="border-r border-slate-200 px-2 py-1.5 text-left">Movement Details</th>
                                                        <th className="px-2 py-1.5 text-left">Remarks</th>
                                                    </tr>
                                                </thead>
                                                <tbody>
                                                    {day.rows.map((row, idx) => (
                                                        <tr key={row.id} className="border-b border-slate-200 last:border-b-0 hover:bg-slate-50/50">
                                                            <td className="border-r border-slate-200 px-2 py-1.5 text-center tabular-nums">
                                                                {idx + 1}
                                                            </td>
                                                            <td className="border-r border-slate-200 px-2 py-1.5">
                                                                <div className="font-semibold text-slate-900">{row.employee_name}</div>
                                                                <div className="text-[11px] text-slate-500">
                                                                    ID: {row.employee_id} · {row.designation} · {row.department}
                                                                </div>
                                                            </td>
                                                            <td className="border-r border-slate-200 px-2 py-1.5 text-center font-medium">
                                                                {row.check_in || <span className="text-slate-400">-</span>}
                                                            </td>
                                                            <td className="border-r border-slate-200 px-2 py-1.5 text-center font-medium">
                                                                {row.check_out || <span className="text-slate-400">-</span>}
                                                            </td>
                                                            <td className={`border-r border-slate-200 px-2 py-1.5 text-center ${statusClass(row.status)}`}>
                                                                {row.status.replace('_', ' ').replace(/\b\w/g, (c) => c.toUpperCase())}
                                                            </td>
                                                            <td className="border-r border-slate-200 px-2 py-1.5 text-center text-slate-600">
                                                                {row.device}
                                                            </td>
                                                            <td className="border-r border-slate-200 px-2 py-1.5">
                                                                {row.movements.length > 0 ? (
                                                                    <div className="space-y-1">
                                                                        {row.movements.map((m, mIdx) => (
                                                                            <div key={mIdx} className="rounded border border-slate-200 bg-slate-50 px-1.5 py-1 text-[11px]">
                                                                                <span className="font-semibold">{m.type}</span> ({m.from} - {m.to})
                                                                                {m.purpose && <div className="text-slate-600">{m.purpose}</div>}
                                                                                {m.destination && <div className="text-slate-500">Dest: {m.destination}</div>}
                                                                            </div>
                                                                        ))}
                                                                    </div>
                                                                ) : (
                                                                    <span className="text-slate-400">No Movement</span>
                                                                )}
                                                            </td>
                                                            <td className="px-2 py-1.5 text-[11px] text-slate-700">
                                                                {row.auto_remarks && (
                                                                    <div>
                                                                        <span className="font-semibold">Auto:</span> {row.auto_remarks}
                                                                    </div>
                                                                )}
                                                                {row.remarks && (
                                                                    <div>
                                                                        <span className="font-semibold">Manual:</span> {row.remarks}
                                                                    </div>
                                                                )}
                                                                {!row.auto_remarks && !row.remarks && (
                                                                    <span className="text-slate-400">-</span>
                                                                )}
                                                            </td>
                                                        </tr>
                                                    ))}
                                                </tbody>
                                            </table>
                                        </div>
                                            ) : (
                                                <div className="px-3 py-3 text-center text-xs italic text-slate-500">
                                                    {day.is_holiday
                                                        ? `Holiday: ${day.holiday_title || ''} ${day.holiday_description ? '- ' + day.holiday_description : ''}`
                                                        : day.is_weekend
                                                          ? 'Weekend Day - No attendance records'
                                                          : 'No attendance records found for this date'}
                                                </div>
                                            ))}
                                    </div>
                                );
                            })}
                        </div>

                        {signatureBlocks.length > 0 && <PayrollReportSignatureSection blocks={signatureBlocks} />}
                    </PayrollSectionCard>
                )}
            </PayrollPage>
        </Layout>
    );
}
