<?php

namespace App\Http\Controllers\Leave;

use App\Http\Controllers\Controller;
use App\Services\LeaveReportService;
use App\Support\BangladeshDate;
use App\Support\LeaveReportXlsxExporter;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Validator;
use Illuminate\View\View;
use Inertia\Inertia;
use Inertia\Response as InertiaResponse;
use Mpdf\Mpdf;

class LeaveReportController extends Controller
{
    private const FILTER_LABELS = [
        'branch_id' => ['Branch', 'branches'],
        'project_id' => ['Project', 'projects'],
        'department_id' => ['Department', 'departments'],
        'leave_type_id' => ['Leave Type', 'leaveTypes'],
    ];

    public function __construct(private LeaveReportService $reports) {}

    public function show(Request $request): InertiaResponse
    {
        $user = $request->user();
        $filters = $this->filters($request);
        $options = $this->reports->filterOptions($user);
        $selectedEmployee = $this->reports->employeeOption($user, $filters['employee_id']);
        $query = array_filter($filters, fn ($value) => $value !== null) + ['section' => 'leave'];
        $summary = $this->reports->summary($user, $filters, max(1, $request->integer('page', 1)));
        $summary['rows']->withPath(route('leave.applications.report'))->appends($query);

        return Inertia::render('leave/applications/report', [
            'filters' => $filters,
            'filterOptions' => $options,
            'selectedEmployee' => $selectedEmployee,
            'metadata' => $this->metadata($filters, $options, $selectedEmployee),
            'rows' => $summary['rows'],
            'branches' => $summary['branches'],
            'totals' => $summary['totals'],
            'urls' => [
                'report' => route('leave.applications.report'),
                'employees' => route('leave.applications.report.employees'),
                'ledger' => route('leave.applications.report.ledger', $query),
                'print' => route('leave.applications.report.print', $query),
                'pdf' => $user->hasPermission('reports.export') ? route('leave.applications.report.pdf', $query) : null,
                'excel' => $user->hasPermission('reports.export') ? route('leave.applications.report.excel', $query) : null,
            ],
        ]);
    }

    public function employees(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'branch_id' => 'nullable|integer|min:1',
            'project_id' => 'nullable|integer|min:1',
            'department_id' => 'nullable|integer|min:1',
            'search' => 'nullable|string|max:100',
        ]);

        return response()->json($this->reports->employeeOptions($request->user(), $filters, trim($filters['search'] ?? '')));
    }

    public function ledger(Request $request): JsonResponse
    {
        $request->validate(['ledger_employee_id' => 'required|integer|min:1']);

        return response()->json($this->reports->ledger($request->user(), $this->filters($request, $request->integer('ledger_employee_id'))));
    }

    public function print(Request $request): View
    {
        return view('leave.reports.document', $this->documentData($request) + ['printMode' => true]);
    }

    public function pdf(Request $request): Response
    {
        $data = $this->documentData($request);
        $mpdf = new Mpdf([
            'mode' => 'utf-8', 'format' => 'A4-L', 'margin_left' => 7, 'margin_right' => 7,
            'margin_top' => 8, 'margin_bottom' => 8, 'default_font' => 'dejavusans',
            'autoScriptToLang' => true, 'autoLangToFont' => true,
        ]);
        $mpdf->SetTitle($data['title']);
        $mpdf->SetAuthor($data['companyName']);
        $html = view('leave.reports.document', $data + ['pdfMode' => true])->render();
        $limit = 'pcre.backtrack_limit';
        $previousLimit = ini_set($limit, (string) max((int) ini_get($limit), strlen($html) + 1024));
        try {
            $mpdf->WriteHTML($html);
        } finally {
            if ($previousLimit !== false) {
                ini_set($limit, $previousLimit);
            }
        }

        return response($mpdf->Output('', 'S'), 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'attachment; filename="'.$data['filename'].'.pdf"',
        ]);
    }

    public function excel(Request $request): Response
    {
        $data = $this->documentData($request, true);

        return LeaveReportXlsxExporter::download($data);
    }

    private function documentData(Request $request, bool $excel = false): array
    {
        $input = $request->validate(['ledger_employee_id' => 'nullable|integer|min:1']);
        $employeeId = isset($input['ledger_employee_id']) ? (int) $input['ledger_employee_id'] : null;
        $filters = $this->filters($request, $employeeId);
        $user = $request->user();
        $ledger = $employeeId ? $this->reports->ledger($user, $filters) : null;
        $summary = $ledger ? null : $this->reports->summary($user, $filters, includeLedger: $excel);
        $options = $this->reports->filterOptions($user);
        $employee = $ledger['employee'] ?? $this->reports->employeeOption($user, $filters['employee_id']);

        return $this->metadata($filters, $options, $employee) + [
            'title' => $ledger ? 'Employee Leave Ledger' : 'Employee-wise Leave Report',
            'filename' => ($ledger ? 'leave-ledger-'.$employeeId : 'leave-report').'-'.$filters['start_date'].'-to-'.$filters['end_date'],
            'summary' => $summary,
            'ledger' => $ledger,
        ];
    }

    private function filters(Request $request, ?int $ledgerEmployeeId = null): array
    {
        $today = BangladeshDate::now();
        $dates = [
            'start_date' => $request->input('start_date', $today->copy()->startOfMonth()->toDateString()),
            'end_date' => $request->input('end_date', $today->toDateString()),
        ];
        $ids = $request->only([...array_keys(self::FILTER_LABELS), 'employee_id']);
        $ids = array_map(fn ($value) => $value === 'all' ? null : $value, $ids);
        $data = Validator::make($dates + $ids + $request->only('leave_usage'), [
            'start_date' => 'required|date_format:Y-m-d',
            'end_date' => 'required|date_format:Y-m-d|after_or_equal:start_date',
            'branch_id' => 'nullable|integer|min:1',
            'project_id' => 'nullable|integer|min:1',
            'department_id' => 'nullable|integer|min:1',
            'leave_type_id' => 'nullable|integer|min:1',
            'employee_id' => 'nullable|integer|min:1',
            'leave_usage' => 'nullable|in:all,used',
        ])->validate();

        $filters = array_intersect_key($data, $dates);
        foreach ([...array_keys(self::FILTER_LABELS), 'employee_id'] as $key) {
            $filters[$key] = isset($data[$key]) ? (int) $data[$key] : null;
        }
        $filters['employee_id'] = $ledgerEmployeeId ?? $filters['employee_id'];
        $filters['leave_usage'] = $data['leave_usage'] ?? 'all';

        return $filters;
    }

    private function metadata(array $filters, array $options, ?array $employee): array
    {
        $start = CarbonImmutable::parse($filters['start_date']);
        $end = CarbonImmutable::parse($filters['end_date']);
        $labels = [];
        foreach (self::FILTER_LABELS as $key => [$label, $optionsKey]) {
            $option = $filters[$key] ? $options[$optionsKey]->firstWhere('id', $filters[$key]) : null;
            $labels[$label] = $option?->name ?? ($filters[$key] ? 'Unavailable' : 'All');
            $code = $key === 'branch_id' ? trim((string) $option?->branch_code) : '';
            if ($code !== '') {
                $labels[$label] .= ' ('.$code.')';
            }
        }
        $labels['Leave Usage'] = $filters['leave_usage'] === 'used' ? 'Took approved leave' : 'All';
        if ($filters['employee_id']) {
            $labels['Employee'] = $employee['name'] ?? 'Unavailable';
        }

        return [
            'companyName' => (string) config('payroll_reports.company_name'),
            'companyAddress' => (string) config('payroll_reports.company_address'),
            'period' => $start->format(BangladeshDate::DISPLAY_FORMAT).' – '.$end->format(BangladeshDate::DISPLAY_FORMAT),
            'balanceYear' => $end->year,
            'filterLabels' => $labels,
        ];
    }
}
