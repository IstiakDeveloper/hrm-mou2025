<?php

namespace App\Http\Controllers;

use App\Models\Attendance;
use App\Models\AttendanceSetting;
use App\Models\Branch;
use App\Models\Department;
use App\Models\Employee;
use App\Models\Holiday;
use App\Models\LeaveApplication;
use App\Models\Movement;
use App\Models\Project;
use App\Services\OrganogramAccessService;
use App\Support\HeadOfficeOrganogram;
use App\Support\MonthlyAttendanceCalculator;
use App\Support\MonthlyAttendanceXlsxExporter;
use App\Support\PayrollReportPrintPdf;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Mpdf\Mpdf;

class AttendanceExportController extends Controller
{
    /**
     * Print-friendly monthly attendance view (A4 landscape).
     */
    public function printMonthly(Request $request)
    {
        $data = $this->buildMonthlyDocumentData($request);

        return view('exports.attendance-monthly', array_merge($data, [
            'printMode' => true,
            'pdfMode' => false,
        ]));
    }

    /**
     * Export monthly attendance as PDF.
     */
    public function exportMonthlyPdf(Request $request)
    {
        try {
            $data = $this->buildMonthlyDocumentData($request);

            if ($data['employees']->isEmpty()) {
                return back()->with('error', 'No employees found with the current filters.');
            }

            if (ob_get_level()) {
                ob_end_clean();
            }

            $fileName = 'monthly_attendance_'.$data['monthRaw'].'.pdf';

            $html = view('exports.attendance-monthly', array_merge($data, [
                'printMode' => false,
                'pdfMode' => true,
            ]))->render();

            if (PayrollReportPrintPdf::canGenerate()) {
                $pdfBinary = PayrollReportPrintPdf::generate($html);

                return response()->make($pdfBinary, 200, [
                    'Content-Type' => 'application/pdf',
                    'Content-Disposition' => 'attachment; filename="'.$fileName.'"',
                    'Cache-Control' => 'private, max-age=0, must-revalidate',
                ]);
            }

            if (class_exists(Mpdf::class)) {
                $mpdf = new Mpdf([
                    'mode' => 'utf-8',
                    'format' => 'A4-L',
                    'margin_left' => 4,
                    'margin_right' => 4,
                    'margin_top' => 4,
                    'margin_bottom' => 4,
                    'default_font' => 'dejavusans',
                    'shrink_tables_to_fit' => 1.2,
                ]);
                $mpdf->WriteHTML($html);

                return response()->make($mpdf->Output($fileName, 'S'), 200, [
                    'Content-Type' => 'application/pdf',
                    'Content-Disposition' => 'attachment; filename="'.$fileName.'"',
                    'Cache-Control' => 'private, max-age=0, must-revalidate',
                ]);
            }

            $dompdf = new \Dompdf\Dompdf([
                'enable_remote' => false,
                'enable_php' => false,
                'enable_javascript' => false,
                'enable_html5_parser' => false,
                'isFontSubsettingEnabled' => true,
            ]);

            $dompdf->loadHtml($html);
            $dompdf->setPaper('a4', 'landscape');
            $dompdf->render();

            return response()->make($dompdf->output(), 200, [
                'Content-Type' => 'application/pdf',
                'Content-Disposition' => 'attachment; filename="'.$fileName.'"',
                'Cache-Control' => 'private, max-age=0, must-revalidate',
                'Pragma' => 'public',
            ]);
        } catch (\Exception $e) {
            \Log::error('PDF Generation Error: '.$e->getMessage());
            \Log::error($e->getTraceAsString());

            return back()->with('error', 'Failed to generate PDF: '.$e->getMessage());
        }
    }

    /**
     * Export monthly attendance as Excel (.xlsx).
     */
    public function exportMonthlyExcel(Request $request)
    {
        $data = $this->buildMonthlyDocumentData($request);
        $fileName = 'monthly_attendance_'.$data['monthRaw'].'.xlsx';

        return MonthlyAttendanceXlsxExporter::download($fileName, $data);
    }

    /**
     * Build shared monthly attendance data for Print, PDF, and Excel exports.
     *
     * @return array<string, mixed>
     */
    protected function buildMonthlyDocumentData(Request $request): array
    {
        if (function_exists('ini_set')) {
            @ini_set('max_execution_time', '600');
            @ini_set('memory_limit', '2048M');
            @ini_set('pcre.backtrack_limit', '100000000');
            @ini_set('pcre.recursion_limit', '100000000');
        }

        $user = Auth::user();
        $month = $request->month ? Carbon::parse($request->month.'-01') : Carbon::today()->startOfMonth();
        $startDate = $month->copy()->startOfMonth();
        $endDate = $month->copy()->endOfMonth();
        $daysInMonth = $month->daysInMonth;
        $monthLabel = $month->format('F Y');
        $today = Carbon::today()->startOfDay();
        $maxDate = null;
        if ($startDate->gt($today)) {
            $maxDate = $today->copy()->subDay();
        } elseif ($month->isSameMonth($today)) {
            $maxDate = $today->copy();
        }

        $employeesQuery = Employee::with(['department', 'designation', 'branch', 'project'])
            ->where('employees.status', 'active');

        $this->applyEmployeeFilters($employeesQuery, $user, $request);
        $employeesQuery->employedAsOf($endDate);

        HeadOfficeOrganogram::applyToEmployeeQuery($employeesQuery, 'organogram', 'asc');

        $employees = $employeesQuery->get();
        $employeeIds = $employees->pluck('id')->toArray();
        $branchIds = $employees->pluck('current_branch_id')->filter()->unique()->values()->toArray();

        $holidays = Holiday::where(function ($query) use ($startDate, $endDate) {
            $query->whereBetween('date', [$startDate->format('Y-m-d'), $endDate->format('Y-m-d')])
                ->orWhere(function ($q) use ($startDate, $endDate) {
                    $q->where('is_recurring', true)
                        ->whereRaw(
                            'MONTH(date) = ? AND DAY(date) BETWEEN ? AND ?',
                            [$startDate->month, 1, $endDate->day]
                        );
                });
        })->get();

        $holidayApplicable = [];
        foreach ($holidays as $holiday) {
            $dateKey = Carbon::parse($holiday->date)->format('Y-m-d');
            $raw = $holiday->applicable_branches;
            $applicableBranches = is_array($raw) ? $raw : (json_decode($raw ?? '[]', true) ?: []);
            if (empty($applicableBranches)) {
                $holidayApplicable['*'][$dateKey] = true;

                continue;
            }
            foreach ($applicableBranches as $bid) {
                $holidayApplicable[(string) $bid][$dateKey] = true;
            }
        }

        $weekendSettings = AttendanceSetting::whereIn('branch_id', $branchIds)
            ->get()
            ->keyBy('branch_id');

        $attendanceSettings = $weekendSettings
            ->mapWithKeys(function ($setting) {
                $raw = $setting->weekend_days ?? [];
                $weekendDays = is_array($raw) ? $raw : (json_decode($raw ?? '[]', true) ?: []);

                return [
                    (int) $setting->branch_id => [
                        'weekend_days' => array_values(array_map('intval', $weekendDays)),
                    ],
                ];
            })->toArray();

        $attendances = Attendance::whereIn('employee_id', $employeeIds)
            ->whereBetween('date', [$startDate->format('Y-m-d'), $endDate->format('Y-m-d')])
            ->get()
            ->groupBy('employee_id');

        $attendanceByEmployeeDate = [];
        foreach ($attendances as $empId => $rows) {
            foreach ($rows as $row) {
                $attendanceByEmployeeDate[(int) $empId][Carbon::parse($row->date)->format('Y-m-d')] = [
                    'status' => $row->status,
                    'check_in' => $row->check_in,
                    'check_out' => $row->check_out,
                    'shift_type' => $row->shift_type,
                ];
            }
        }

        $leaveApps = LeaveApplication::with('leaveType')
            ->whereIn('employee_id', $employeeIds)
            ->where('status', 'approved')
            ->whereDate('start_date', '<=', $endDate)
            ->whereDate('end_date', '>=', $startDate)
            ->get();

        $leaveDays = [];
        foreach ($leaveApps as $app) {
            $empId = (int) $app->employee_id;
            $typeName = $app->leaveType?->name ?? 'Leave';
            $cur = Carbon::parse($app->start_date)->startOfDay()->max($startDate->copy()->startOfDay());
            $end = $app->inclusiveEndDate()->min($endDate->copy()->startOfDay());
            while ($cur->lte($end)) {
                $leaveDays[$empId][$cur->format('Y-m-d')] = $typeName;
                $cur->addDay();
            }
        }

        $movementsByEmployee = Movement::whereIn('employee_id', $employeeIds)
            ->forAttendanceReportPeriod($startDate->toDateString(), $endDate->toDateString())
            ->get()
            ->groupBy('employee_id')
            ->map(fn ($ms) => $ms->values()->all())
            ->toArray();

        $globalWeekendRaw = AttendanceSetting::global()->weekend_days;
        $defaultWeekendDays = is_array($globalWeekendRaw)
            ? array_values(array_map('intval', $globalWeekendRaw))
            : (json_decode($globalWeekendRaw ?? '[]', true) ?: []);
        if (empty($defaultWeekendDays)) {
            $defaultWeekendDays = [5, 6];
        }

        $calc = MonthlyAttendanceCalculator::compute(
            $employees,
            $month,
            $daysInMonth,
            $maxDate,
            $attendanceSettings,
            $movementsByEmployee,
            $leaveDays,
            $holidayApplicable,
            $attendanceByEmployeeDate,
            $defaultWeekendDays
        );

        $employeesWithSummary = collect();
        foreach ($employees as $employee) {
            $empId = (int) $employee->id;
            $summary = $calc['summaryByEmployee'][$empId] ?? [
                'present' => 0, 'absent' => 0, 'late' => 0, 'half_day' => 0, 'leave' => 0, 'on_duty' => 0, 'weekend' => 0, 'holiday' => 0,
            ];
            $dailyStatus = $calc['dailyStatusByEmployee'][$empId] ?? [];

            $employeesWithSummary->push([
                'employee' => $employee,
                'summary' => $summary,
                'dailyStatus' => $dailyStatus,
            ]);
        }

        $branchName = null;
        if ($request->filled('branch_id') && $request->branch_id !== 'all') {
            $branchName = Branch::find($request->branch_id)?->name;
        } elseif ($user->isBranchAccount() && $user->branch_id) {
            $branchName = Branch::find($user->branch_id)?->name;
        }

        $departmentName = null;
        if ($request->filled('department_id') && $request->department_id !== 'all') {
            $departmentName = Department::find($request->department_id)?->name;
        }

        $projectName = null;
        if ($request->filled('project_id') && $request->project_id !== 'all') {
            $projectName = Project::find($request->project_id)?->name;
        }

        return [
            'employees' => $employeesWithSummary,
            'month' => $monthLabel,
            'monthRaw' => $month->format('Y-m'),
            'daysInMonth' => $daysInMonth,
            'companyName' => config('payroll_reports.company_name', config('app.name', 'Mousumi')),
            'companyAddress' => config('payroll_reports.company_address', ''),
            'generatedAt' => now()->format('d-m-Y H:i'),
            'generatedBy' => $user->name,
            'branchName' => $branchName,
            'departmentName' => $departmentName,
            'projectName' => $projectName,
        ];
    }

    /**
     * Apply employee filters based on user permissions and request params.
     * Copied from AttendanceController to maintain consistency.
     */
    protected function applyEmployeeFilters($query, $user, $request)
    {
        $deptHeadScope = OrganogramAccessService::departmentIdsForDepartmentHeadScope($user);

        if ($user->isBranchAccount()) {
            $bid = (int) ($user->branch_id ?: 0);
            if ($bid > 0) {
                $query->where('employees.current_branch_id', $bid);
            } else {
                $query->whereRaw('1 = 0');
            }
        } elseif ($user->employee_id && ! $user->hasPermission('branch_manager') && $deptHeadScope === []) {
            $query->where('employees.id', $user->employee_id);
        } elseif ($user->hasPermission('branch_manager') && $user->branch_id) {
            $query->where('employees.current_branch_id', $user->branch_id);
        } elseif ($deptHeadScope !== []) {
            $query->whereIn('employees.department_id', $deptHeadScope);
        }

        if ($request->search) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('employees.name_en', 'like', "%{$search}%")
                    ->orWhere('employees.name_bn', 'like', "%{$search}%")
                    ->orWhere('employees.employee_id', 'like', "%{$search}%");
            });
        }

        if (! $user->isBranchAccount() && $request->filled('branch_id') && $request->branch_id !== 'all' && ($user->hasPermission('admin.access') || $user->hasPermission('branch_manager'))) {
            $query->where('employees.current_branch_id', $request->branch_id);
        }

        if ($request->filled('department_id') && $request->department_id !== 'all' &&
            ($user->hasPermission('admin.access') || $user->hasPermission('branch_manager') || OrganogramAccessService::isHeadOfficeDepartmentHead($user))) {
            $query->where('employees.department_id', $request->department_id);
        }

        if ($request->filled('project_id') && $request->project_id !== 'all') {
            $query->where('employees.project_id', $request->project_id);
        }

        return $query;
    }
}
