import { ComboSelect } from '@/components/ComboSelect';
import { PayrollBranchSelect, PayrollComboField, PayrollField } from '@/components/payroll/PayrollFilterGrid';
import { payrollBtnPrimary, PayrollEmptyState, PayrollPage, PayrollPageHeader, PayrollSectionCard } from '@/components/payroll/PayrollPageShell';
import { PayrollReportDocumentHeader } from '@/components/payroll/PayrollReportDocumentHeader';
import { Button } from '@/components/ui/button';
import { DatePicker } from '@/components/ui/date-picker';
import Layout from '@/layouts/AdminLayout';
import { formatDisplayDate, parseFormDateValue, SERVER_DATE_FMT } from '@/lib/display-date';
import type { PayrollBranchOption } from '@/lib/payroll-branches';
import { Head, Link, router } from '@inertiajs/react';
import { format } from 'date-fns';
import { BarChart3, ChevronDown, ChevronRight, Download, FileSpreadsheet, Printer, Search } from 'lucide-react';
import { Fragment, useEffect, useMemo, useState, type FormEvent, type ReactNode } from 'react';

type Option = { id: number; name: string };
type Employee = Option & { employee_code: string | null };
type PostingFilter = 'branch_id' | 'project_id' | 'department_id';
type IdFilter = PostingFilter | 'leave_type_id' | 'employee_id';
type Filters = Record<IdFilter, number | null> & { start_date: string; end_date: string; leave_usage: 'all' | 'used' };
type DraftFilters = Record<keyof Filters, string>;
type Totals = { paid: number; unpaid: number; approved: number; available: number | null };
type ReportRow = Employee &
    Totals & {
        number: number;
        designation: string | null;
        branch_key: string;
        branch: string;
        project: string | null;
        department: string | null;
    };
type Ledger = {
    dates: { date: string; type: string; paid: boolean; days: number; application_id: number }[];
    totals: Totals;
};
type ExportUrls = { print: string; pdf: string | null; excel: string | null };
type Props = {
    filters: Filters;
    filterOptions: { branches: PayrollBranchOption[]; projects: Option[]; departments: Option[]; leaveTypes: Option[] };
    selectedEmployee: Employee | null;
    metadata: { companyName: string; companyAddress: string; period: string; balanceYear: number; filterLabels: Record<string, string> };
    rows: { data: ReportRow[]; from: number | null; to: number | null; total: number; prev_page_url: string | null; next_page_url: string | null };
    branches: Record<string, { totals: Totals; last_number: number }>;
    totals: Totals;
    urls: ExportUrls & { report: string; employees: string; ledger: string };
};

const cell = 'border border-slate-300 px-2 py-1.5';
const table = 'w-full border-collapse text-xs text-slate-900';
const heading = 'bg-slate-100 text-slate-800';

function withLedgerEmployee(url: string, employeeId: number) {
    const target = new URL(url, window.location.origin);
    target.searchParams.set('ledger_employee_id', String(employeeId));
    return target.toString();
}

function ExportActions({ urls, employeeId }: { urls: ExportUrls; employeeId?: number }) {
    const href = (url: string) => (employeeId ? withLedgerEmployee(url, employeeId) : url);

    return (
        <div className="flex flex-wrap gap-2">
            <Button asChild variant="outline" size="sm">
                <a href={href(urls.print)} target="_blank" rel="noreferrer">
                    <Printer /> Print
                </a>
            </Button>
            {urls.pdf && (
                <Button asChild variant="outline" size="sm">
                    <a href={href(urls.pdf)}>
                        <Download /> PDF
                    </a>
                </Button>
            )}
            {urls.excel && (
                <Button asChild variant="outline" size="sm">
                    <a href={href(urls.excel)}>
                        <FileSpreadsheet /> Excel
                    </a>
                </Button>
            )}
        </div>
    );
}

function TotalCells({ totals, approvedButton }: { totals: Totals; approvedButton?: ReactNode }) {
    return (
        <>
            <td className={`${cell} text-right tabular-nums`}>{totals.paid}</td>
            <td className={`${cell} text-right tabular-nums`}>{totals.unpaid}</td>
            <td className={`${cell} text-right font-semibold tabular-nums`}>{approvedButton ?? totals.approved}</td>
            <td className={`${cell} text-right tabular-nums`}>{totals.available ?? 'Not allocated'}</td>
        </>
    );
}

function EmployeeLedger({ employeeId, url, exports }: { employeeId: number; url: string; exports: ExportUrls }) {
    const [state, setState] = useState<{ ledger?: Ledger; failed?: boolean }>({});
    const [attempt, setAttempt] = useState(0);

    useEffect(() => {
        const controller = new AbortController();
        fetch(withLedgerEmployee(url, employeeId), { signal: controller.signal, headers: { Accept: 'application/json' } })
            .then((response) => {
                if (!response.ok) throw new Error('Ledger request failed');
                return response.json() as Promise<Ledger>;
            })
            .then((ledger) => setState({ ledger }))
            .catch(() => {
                if (!controller.signal.aborted) setState({ failed: true });
            });

        return () => controller.abort();
    }, [url, employeeId, attempt]);

    if (state.failed) {
        return (
            <div role="alert" className="flex items-center gap-3 py-2">
                Could not load the leave ledger.
                <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                        setState({});
                        setAttempt(attempt + 1);
                    }}
                >
                    Retry
                </Button>
            </div>
        );
    }
    if (!state.ledger)
        return (
            <p role="status" className="py-2">
                Loading leave ledger…
            </p>
        );

    const { dates, totals } = state.ledger;
    return (
        <div className="space-y-3 py-2">
            <div className="flex flex-wrap items-center justify-between gap-2">
                <h3 className="font-semibold">Approved Leave Dates</h3>
                <ExportActions urls={exports} employeeId={employeeId} />
            </div>
            {dates.length === 0 ? (
                <p>No approved leave dates in this period.</p>
            ) : (
                <table className={table} aria-label="Approved leave dates">
                    <thead className={heading}>
                        <tr>
                            {['Leave Date', 'Leave Type', 'Pay Status', 'Days', 'Application Ref'].map((label) => (
                                <th key={label} scope="col" className={cell}>
                                    {label}
                                </th>
                            ))}
                        </tr>
                    </thead>
                    <tbody>
                        {dates.map((entry) => (
                            <tr key={`${entry.application_id}-${entry.date}`}>
                                <td className={cell}>
                                    <time dateTime={entry.date}>{formatDisplayDate(entry.date)}</time>
                                </td>
                                <td className={cell}>{entry.type}</td>
                                <td className={cell}>{entry.paid ? 'Paid' : 'Unpaid'}</td>
                                <td className={`${cell} text-right`}>{entry.days}</td>
                                <td className={cell}>#{entry.application_id}</td>
                            </tr>
                        ))}
                        <tr className={`${heading} font-semibold`}>
                            <th scope="row" colSpan={3} className={`${cell} text-left`}>
                                Total Approved Days
                            </th>
                            <td className={`${cell} text-right`}>{totals.approved}</td>
                            <td className={cell} />
                        </tr>
                    </tbody>
                </table>
            )}
        </div>
    );
}

function ReportFilters({ filters, filterOptions, selectedEmployee, urls }: Props) {
    const [draft, setDraft] = useState<DraftFilters>({
        start_date: filters.start_date,
        end_date: filters.end_date,
        branch_id: String(filters.branch_id ?? ''),
        project_id: String(filters.project_id ?? ''),
        department_id: String(filters.department_id ?? ''),
        employee_id: String(filters.employee_id ?? ''),
        leave_type_id: String(filters.leave_type_id ?? ''),
        leave_usage: filters.leave_usage,
    });
    const [employee, setEmployee] = useState(selectedEmployee);
    const [employees, setEmployees] = useState<Employee[]>([]);
    const [search, setSearch] = useState('');
    const [lookupFailed, setLookupFailed] = useState(false);
    const [errors, setErrors] = useState<string[]>([]);
    const [processing, setProcessing] = useState(false);
    const from = useMemo(() => parseFormDateValue(draft.start_date), [draft.start_date]);
    const to = useMemo(() => parseFormDateValue(draft.end_date), [draft.end_date]);
    const { branch_id, department_id, project_id } = draft;

    useEffect(() => {
        const controller = new AbortController();
        const timer = window.setTimeout(() => {
            const url = new URL(urls.employees, window.location.origin);
            for (const [key, value] of Object.entries({ branch_id, department_id, project_id, search })) {
                if (value) url.searchParams.set(key, value);
            }
            fetch(url, { signal: controller.signal, headers: { Accept: 'application/json' } })
                .then((response) => {
                    if (!response.ok) throw new Error('Employee lookup failed');
                    return response.json() as Promise<Employee[]>;
                })
                .then((options) => {
                    setEmployees(options);
                    setLookupFailed(false);
                })
                .catch(() => {
                    if (!controller.signal.aborted) {
                        setEmployees([]);
                        setLookupFailed(true);
                    }
                });
        }, 200);

        return () => {
            window.clearTimeout(timer);
            controller.abort();
        };
    }, [urls.employees, branch_id, department_id, project_id, search]);

    const setFilter = (key: keyof Filters, value: string) => setDraft((previous) => ({ ...previous, [key]: value }));
    const setPosting = (key: PostingFilter, value: string) => {
        setDraft((previous) => ({ ...previous, [key]: value, employee_id: '' }));
        setEmployee(null);
        setEmployees([]);
    };
    const optionItems = (options: Option[], label: string) => [
        { value: '', label },
        ...options.map((option) => ({ value: String(option.id), label: option.name })),
    ];
    const employeeOptions = employee && !employees.some((option) => option.id === employee.id) ? [employee, ...employees] : employees;
    const employeeItems = optionItems(
        employeeOptions.map((option) => ({ ...option, name: [option.employee_code, option.name].filter(Boolean).join(' — ') })),
        'All employees',
    );

    const generate = (event: FormEvent<HTMLFormElement>) => {
        event.preventDefault();
        if (!draft.start_date || !draft.end_date || draft.end_date < draft.start_date) {
            setErrors(['Enter a valid range. Date To must be on or after Date From.']);
            return;
        }
        const query = Object.fromEntries(Object.entries(draft).filter(([, value]) => value));
        setErrors([]);
        router.get(
            urls.report,
            { ...query, section: 'leave' },
            {
                preserveScroll: true,
                preserveState: 'errors',
                onStart: () => setProcessing(true),
                onError: (validation) => setErrors(Object.values(validation)),
                onFinish: () => setProcessing(false),
            },
        );
    };

    return (
        <PayrollSectionCard title="Report Filters">
            <form onSubmit={generate}>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
                    <PayrollField label="Date From" required>
                        <DatePicker
                            id="leave-report-from"
                            selected={from}
                            onSelect={(date) => setFilter('start_date', date ? format(date, SERVER_DATE_FMT) : '')}
                        />
                    </PayrollField>
                    <PayrollField label="Date To" required>
                        <DatePicker
                            id="leave-report-to"
                            selected={to}
                            onSelect={(date) => setFilter('end_date', date ? format(date, SERVER_DATE_FMT) : '')}
                        />
                    </PayrollField>
                    <PayrollBranchSelect
                        value={draft.branch_id}
                        onChange={(value) => setPosting('branch_id', value)}
                        branches={filterOptions.branches}
                    />
                    <PayrollComboField
                        label="Project"
                        value={draft.project_id}
                        onChange={(value) => setPosting('project_id', value)}
                        items={optionItems(filterOptions.projects, 'All projects')}
                    />
                    <PayrollComboField
                        label="Department"
                        value={draft.department_id}
                        onChange={(value) => setPosting('department_id', value)}
                        items={optionItems(filterOptions.departments, 'All departments')}
                    />
                    <PayrollField label="Employee">
                        <ComboSelect
                            value={draft.employee_id}
                            items={employeeItems}
                            onQueryChange={setSearch}
                            placeholder="Search name or employee ID"
                            emptyText={lookupFailed ? 'Could not load employees.' : 'No employees found.'}
                            onChange={(value) => {
                                setFilter('employee_id', value ?? '');
                                setEmployee(employeeOptions.find((option) => String(option.id) === value) ?? null);
                            }}
                        />
                    </PayrollField>
                    <PayrollComboField
                        label="Leave Type"
                        value={draft.leave_type_id}
                        onChange={(value) => setFilter('leave_type_id', value)}
                        items={optionItems(filterOptions.leaveTypes, 'All leave types')}
                    />
                    <PayrollComboField
                        label="Leave Usage"
                        value={draft.leave_usage}
                        onChange={(value) => setFilter('leave_usage', value || 'all')}
                        items={[
                            { value: 'all', label: 'All' },
                            { value: 'used', label: 'Took approved leave' },
                        ]}
                    />
                </div>
                {errors.length > 0 && (
                    <div role="alert" className="mt-3 text-sm text-red-700">
                        {errors.join(' ')}
                    </div>
                )}
                <div className="mt-4 flex justify-end gap-2 border-t border-slate-100 pt-3">
                    <Button asChild variant="outline" size="sm">
                        <Link href={urls.report} data={{ section: 'leave' }} preserveScroll>
                            Reset
                        </Link>
                    </Button>
                    <Button type="submit" size="sm" className={payrollBtnPrimary} disabled={processing}>
                        <Search />
                        {processing ? 'Generating…' : 'Generate Report'}
                    </Button>
                </div>
            </form>
        </PayrollSectionCard>
    );
}

function ReportPreview({ metadata, rows, branches, totals, urls }: Props) {
    const [expanded, setExpanded] = useState<number | null>(null);
    const toggleLedger = (employeeId: number) => setExpanded((previous) => (previous === employeeId ? null : employeeId));

    return (
        <PayrollSectionCard title="Preview" description="A4 landscape for Print and PDF" className="mt-4">
            <ExportActions urls={urls} />
            <div className="mt-4">
                <PayrollReportDocumentHeader
                    title="Employee-wise Leave Report"
                    companyName={metadata.companyName}
                    companyAddress={metadata.companyAddress}
                />
                <p className="text-center text-xs font-semibold">
                    {metadata.period} | Balance Year {metadata.balanceYear}
                </p>
                <p className="mt-1 text-center text-xs text-slate-600">
                    {Object.entries(metadata.filterLabels)
                        .map(([label, value]) => `${label}: ${value}`)
                        .join(' · ')}
                </p>
                <p className="my-2 text-center text-xs text-slate-600">
                    Available days reflect the stored leave balance for the listed year. Branch, project and department reflect current posting.
                </p>
            </div>
            {rows.data.length === 0 ? (
                <PayrollEmptyState message="No employees match the selected filters." />
            ) : (
                <div className="overflow-x-auto">
                    <table className={`${table} min-w-[960px]`}>
                        <caption className="sr-only">Employee-wise leave report</caption>
                        <thead className={heading}>
                            <tr>
                                <th colSpan={7} scope="colgroup" className={cell}>
                                    Employee Details
                                </th>
                                <th colSpan={3} scope="colgroup" className={cell}>
                                    Selected Period
                                </th>
                                <th scope="col" className={cell}>
                                    Balance Year {metadata.balanceYear}
                                </th>
                            </tr>
                            <tr>
                                {[
                                    'SL',
                                    'Employee ID',
                                    'Employee Name',
                                    'Designation',
                                    'Branch',
                                    'Project',
                                    'Department',
                                    'Paid Days',
                                    'Unpaid Days',
                                    'Total Approved Days',
                                    'Available Paid Days',
                                ].map((label) => (
                                    <th key={label} scope="col" className={cell}>
                                        {label}
                                    </th>
                                ))}
                            </tr>
                        </thead>
                        <tbody>
                            {rows.data.map((row, index) => (
                                <Fragment key={row.id}>
                                    {rows.data[index - 1]?.branch_key !== row.branch_key && (
                                        <tr className="bg-slate-100">
                                            <th scope="row" colSpan={11} className={`${cell} text-left`}>
                                                {row.branch}
                                            </th>
                                        </tr>
                                    )}
                                    <tr className="hover:bg-slate-50">
                                        <td className={`${cell} text-right`}>{row.number}</td>
                                        <td className={cell}>{row.employee_code ?? '—'}</td>
                                        <th scope="row" className={`${cell} text-left`}>
                                            <button
                                                type="button"
                                                aria-expanded={expanded === row.id}
                                                aria-controls={expanded === row.id ? `leave-ledger-${row.id}` : undefined}
                                                className="inline-flex items-center gap-1 text-left font-semibold text-emerald-700 hover:underline"
                                                onClick={() => toggleLedger(row.id)}
                                            >
                                                {expanded === row.id ? (
                                                    <ChevronDown className="size-3 shrink-0" />
                                                ) : (
                                                    <ChevronRight className="size-3 shrink-0" />
                                                )}{' '}
                                                {row.name}
                                            </button>
                                        </th>
                                        <td className={cell}>{row.designation ?? '—'}</td>
                                        <td className={cell}>{row.branch}</td>
                                        <td className={cell}>{row.project ?? '—'}</td>
                                        <td className={cell}>{row.department ?? '—'}</td>
                                        <TotalCells
                                            totals={row}
                                            approvedButton={
                                                <button
                                                    type="button"
                                                    className="text-emerald-700 underline underline-offset-2"
                                                    aria-label={`${row.approved} approved leave days for ${row.name}`}
                                                    aria-expanded={expanded === row.id}
                                                    aria-controls={expanded === row.id ? `leave-ledger-${row.id}` : undefined}
                                                    onClick={() => toggleLedger(row.id)}
                                                >
                                                    {row.approved}
                                                </button>
                                            }
                                        />
                                    </tr>
                                    {expanded === row.id && (
                                        <tr>
                                            <td colSpan={11} className={`${cell} bg-slate-50`} id={`leave-ledger-${row.id}`}>
                                                <EmployeeLedger employeeId={row.id} url={urls.ledger} exports={urls} />
                                            </td>
                                        </tr>
                                    )}
                                    {branches[row.branch_key].last_number === row.number && (
                                        <tr className={`${heading} font-semibold`}>
                                            <th scope="row" colSpan={7} className={`${cell} text-left`}>
                                                Branch Subtotal
                                            </th>
                                            <TotalCells totals={branches[row.branch_key].totals} />
                                        </tr>
                                    )}
                                </Fragment>
                            ))}
                            <tr className="bg-slate-200 font-semibold">
                                <th scope="row" colSpan={7} className={`${cell} text-left`}>
                                    Grand Total
                                </th>
                                <TotalCells totals={totals} />
                            </tr>
                        </tbody>
                    </table>
                </div>
            )}
            {rows.total > 0 && (
                <nav aria-label="Leave report pages" className="mt-3 flex flex-wrap items-center justify-between gap-2 text-xs text-slate-600">
                    <span>
                        {rows.from ?? 0}–{rows.to ?? 0} of {rows.total} employees
                    </span>
                    <div className="flex gap-2">
                        {rows.prev_page_url && (
                            <Button asChild variant="outline" size="sm">
                                <Link href={rows.prev_page_url} preserveScroll>
                                    Previous
                                </Link>
                            </Button>
                        )}
                        {rows.next_page_url && (
                            <Button asChild variant="outline" size="sm">
                                <Link href={rows.next_page_url} preserveScroll>
                                    Next
                                </Link>
                            </Button>
                        )}
                    </div>
                </nav>
            )}
        </PayrollSectionCard>
    );
}

export default function LeaveReport(props: Props) {
    const filterKey = JSON.stringify(props.filters);

    return (
        <Layout>
            <Head title="Leave Report" />
            <PayrollPage>
                <PayrollPageHeader title="Leave Report" icon={BarChart3} />
                <ReportFilters key={filterKey} {...props} />
                <ReportPreview key={filterKey} {...props} />
            </PayrollPage>
        </Layout>
    );
}
