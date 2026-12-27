<?php

namespace App\Services;

use App\Models\Employee;
use App\Models\SalaryHead;
use App\Models\SalaryHeadModification;
use App\Models\SalaryStructure;
use App\Models\SalaryWithheld;
use Carbon\Carbon;
use Illuminate\Support\Collection;

class PayrollCalculationService
{
    /** @var Collection<int, SalaryHead>|null */
    protected ?Collection $activeComponentHeads = null;

    protected ?SalaryHead $basicHead = null;

    protected ?SalaryHead $pfHead = null;

    protected ?SalaryHead $taxHead = null;

    /** @var Collection<int, Collection<int, SalaryHeadModification>>|null */
    protected ?Collection $batchModificationsByEmployee = null;

    /** @var Collection<string, SalaryStructure>|null */
    protected ?Collection $batchStructures = null;

    /** @var array<int, true> */
    protected array $batchWithheldEmployeeIds = [];

    protected bool $batchMode = false;

    public function __construct(
        protected TaxSlabService $taxSlabService,
        protected EmployeeProvidentFundService $pfService,
        protected EmployeeLoanService $loanService,
        protected ProbationSalaryService $probationSalaryService,
        protected FixedSalaryService $fixedSalaryService,
        protected SeparationPayrollService $separationPayrollService,
    ) {}

    /**
     * @return array{
     *   basic_salary: float,
     *   gross_salary: float,
     *   total_deduction: float,
     *   net_payable: float,
     *   pf_employee_contribution: float,
     *   pf_employer_contribution: float,
     *   income_tax: float,
     *   loan_deductions: list<array{installment: \App\Models\EmployeeLoanInstallment, loan: \App\Models\EmployeeLoan, amount: float, salary_head_id: int, head_name: string}>,
     *   lines: list<array{salary_head_id: ?int, head_name: string, type: string, amount_type: string, input_value: float, computed_amount: float, sort_order: int}>,
     *   grade_label: ?string,
     *   step_number: ?int,
     *   warnings: list<string>
     * }
     */
    public function calculateForEmployee(
        Employee $employee,
        Carbon $processDate,
        string $salaryType = 'salary',
        ?int $payrollYear = null,
        ?int $payrollMonth = null,
    ): array {
        if ($salaryType !== 'salary') {
            return $this->calculateWithoutStatutory($employee, $processDate, $salaryType, $payrollYear, $payrollMonth);
        }

        $warnings = [];
        $lines = [];
        $sort = 0;

        if ($this->probationSalaryService->isOnProbation($employee, $processDate)) {
            $probationAmount = (float) ($this->probationSalaryService->resolveAmount($employee, $processDate) ?? 0);
            $result = $this->calculateProbationSalary(
                $employee,
                $processDate,
                $probationAmount,
                $salaryType,
                $payrollYear,
                $payrollMonth,
            );

            if ($probationAmount <= 0) {
                $result['warnings'][] = 'Employee is on probation but no probation salary matched (configure rules or override in Payroll → Probation Salary).';
            }

            return $this->finalizePayrollResult($employee, $salaryType, $payrollYear, $payrollMonth, $result);
        }

        if ($this->fixedSalaryService->applies($employee, $processDate)) {
            $fixedAmount = (float) ($this->fixedSalaryService->resolveAmount($employee) ?? 0);
            $result = $this->calculateFixedSalary(
                $employee,
                $processDate,
                $fixedAmount,
                $salaryType,
                $payrollYear,
                $payrollMonth,
            );

            if ($fixedAmount <= 0) {
                $result['warnings'][] = 'Employee has no grade assignment and no fixed salary (configure in Payroll → Fixed Salary).';
            }

            return $this->finalizePayrollResult($employee, $salaryType, $payrollYear, $payrollMonth, $result);
        }

        $structure = null;
        $basic = $employee->resolveBasicSalary();
        $hasCustomSalary = $employee->hasEffectiveCustomBasic();
        $gradeLabel = null;
        $stepNumber = null;
        $hasPayrollAssignment = $employee->payscale_id
            && $employee->salary_grade_id
            && $employee->salary_step_id;

        // Custom path only when assignment component overrides exist.
        // Stale custom_salary_assigned_at + step basic (no mods) must not suppress HR/PF/etc.
        $assignmentMods = ($hasCustomSalary && $hasPayrollAssignment)
            ? $this->activeAssignmentModifications($employee->id, $processDate)
            : collect();
        $hasCustomComponentOverrides = $assignmentMods->isNotEmpty();

        if ($hasPayrollAssignment) {
            $structure = $hasCustomComponentOverrides ? null : $this->resolveSalaryStructure($employee);

            $gradeLabel = $structure?->grade?->name ?? $employee->salaryGrade?->name;
            $stepNumber = $structure?->step?->step_number ?? $employee->salaryStep?->step_number;

            if ($hasCustomSalary) {
                $basic = SalaryStructureCalculator::roundTaka((float) $employee->basic_salary);
            } elseif ($employee->basic_salary !== null && (float) $employee->basic_salary > 0) {
                $basic = (float) $employee->basic_salary;
            } elseif ($structure) {
                $basic = $structure->basic_salary !== null
                    ? (float) $structure->basic_salary
                    : (float) ($structure->step?->basic_salary ?? $basic);
            } else {
                $basic = (float) ($employee->salaryStep?->basic_salary ?? $basic);
            }
        } else {
            $warnings[] = 'Employee missing payscale/grade/step assignment.';
        }

        $basicHead = $this->resolveBasicHead();
        $modifications = $this->activeModifications($employee->id, $processDate);
        $basicMod = $basicHead ? $modifications->get($basicHead->id) : null;
        if ($basicMod) {
            $basic = (float) $basicMod->amount;
        }

        $basic = SalaryStructureCalculator::roundTaka($basic);

        $lines[] = [
            'salary_head_id' => $basicHead?->id,
            'head_name' => 'Basic',
            'type' => 'earning',
            'amount_type' => 'fixed',
            'input_value' => $basic,
            'computed_amount' => $basic,
            'sort_order' => $sort++,
        ];

        if ($hasCustomComponentOverrides) {
            foreach ($assignmentMods as $mod) {
                $head = $mod->relationLoaded('head') ? $mod->head : $mod->head()->first();
                if (! $head || $head->is_basic_head) {
                    continue;
                }

                $lines[] = $this->buildComponentLine(
                    $head,
                    $mod->amount_type,
                    (float) $mod->amount,
                    $basic,
                    $sort++
                );
            }
        } else {
            if ($structure) {
                foreach ($structure->lines as $line) {
                    $head = $line->head;
                    if (! $head || $head->is_basic_head || $this->isStatutoryHead($head)) {
                        continue;
                    }

                    $mod = $modifications->get($head->id);
                    // Leftover assignment overlays apply only with custom basic; otherwise use structure.
                    if ($mod && $mod->reason === EmployeeSalaryAssignmentService::ASSIGNMENT_REASON) {
                        $mod = null;
                    }

                    $lines[] = $this->buildComponentLine(
                        $head,
                        $mod?->amount_type ?? ($line->amount_type ?? 'fixed'),
                        $mod ? (float) $mod->amount : (float) $line->value,
                        $basic,
                        $sort++
                    );
                }
            } elseif ($hasPayrollAssignment) {
                foreach ($this->activeComponentHeads() as $head) {
                    $mod = $modifications->get($head->id);
                    if ($mod && $mod->reason === EmployeeSalaryAssignmentService::ASSIGNMENT_REASON) {
                        $mod = null;
                    }

                    $lines[] = $this->buildComponentLine(
                        $head,
                        $mod?->amount_type ?? ($head->default_amount_type ?? 'fixed'),
                        $mod ? (float) $mod->amount : (float) $head->default_amount,
                        $basic,
                        $sort++
                    );
                }
            }

            // Include any active modifications for heads that are not part of the standard structure
            $processedHeadIds = collect($lines)->pluck('salary_head_id')->filter()->map(fn ($id) => (int) $id)->all();
            foreach ($modifications as $headId => $mod) {
                if ($mod->reason === EmployeeSalaryAssignmentService::ASSIGNMENT_REASON) {
                    continue;
                }
                if (in_array((int) $headId, $processedHeadIds, true)) {
                    continue;
                }
                $extraHead = $mod->relationLoaded('head') ? $mod->head : SalaryHead::find($headId);
                if (! $extraHead || $extraHead->is_basic_head || $this->isStatutoryHead($extraHead)) {
                    continue;
                }

                $lines[] = $this->buildComponentLine(
                    $extraHead,
                    $mod->amount_type ?? 'fixed',
                    (float) $mod->amount,
                    $basic,
                    $sort++
                );
                $processedHeadIds[] = (int) $headId;
            }
        }

        $gross = 0.0;
        foreach ($lines as $line) {
            if ($line['type'] === 'earning') {
                $gross += $line['computed_amount'];
            }
        }
        $gross = SalaryStructureCalculator::roundTaka($gross);

        $pf = ['employee' => 0.0, 'employer' => 0.0];
        $incomeTax = 0.0;

        if ($hasCustomComponentOverrides) {
            $pfHead = $this->resolvePfHead();
            $taxHead = $this->resolveTaxHead();

            foreach ($lines as $line) {
                if (($line['salary_head_id'] ?? null) === $pfHead->id) {
                    $pf['employee'] = (float) $line['computed_amount'];
                    $pf['employer'] = $this->pfService->employerMatchingContribution($pf['employee']);
                }

                if (($line['salary_head_id'] ?? null) === $taxHead->id) {
                    $incomeTax = (float) $line['computed_amount'];
                }
            }
        } else {
            $pfHead = $this->resolvePfHead();
            $pfMod = $pfHead ? $modifications->get($pfHead->id) : null;

            if ($pfMod) {
                $pfAmountType = $pfMod->amount_type ?? 'percentage';
                if ($pfAmountType === 'percentage') {
                    $pf['employee'] = SalaryStructureCalculator::roundTaka(($basic * (float) $pfMod->amount) / 100);
                } else {
                    $pf['employee'] = SalaryStructureCalculator::roundTaka((float) $pfMod->amount);
                }
                $pf['employer'] = $this->pfService->employerMatchingContribution($pf['employee']);

                $lines[] = [
                    'salary_head_id' => $pfHead->id,
                    'head_name' => $pfHead->short_name ?? $pfHead->name,
                    'type' => 'deduction',
                    'amount_type' => $pfAmountType,
                    'input_value' => (float) $pfMod->amount,
                    'computed_amount' => $pf['employee'],
                    'sort_order' => $sort++,
                ];
            } elseif ($this->pfService->isEligible($employee)) {
                $pf = $this->pfService->contributionFromBasic($basic);
                $lines[] = [
                    'salary_head_id' => $pfHead->id,
                    'head_name' => $pfHead->short_name ?? $pfHead->name,
                    'type' => 'deduction',
                    'amount_type' => 'percentage',
                    'input_value' => (float) config('payroll.pf_employee_percent', 10),
                    'computed_amount' => $pf['employee'],
                    'sort_order' => $sort++,
                ];
            }

            $taxHead = $this->resolveTaxHead();
            $taxMod = $taxHead ? $modifications->get($taxHead->id) : null;

            if ($taxMod) {
                $taxAmountType = $taxMod->amount_type ?? 'fixed';
                if ($taxAmountType === 'percentage') {
                    $incomeTax = SalaryStructureCalculator::roundTaka(($gross * (float) $taxMod->amount) / 100);
                } else {
                    $incomeTax = SalaryStructureCalculator::roundTaka((float) $taxMod->amount);
                }

                $lines[] = [
                    'salary_head_id' => $taxHead->id,
                    'head_name' => $taxHead->short_name ?? $taxHead->name,
                    'type' => 'deduction',
                    'amount_type' => $taxAmountType,
                    'input_value' => (float) $taxMod->amount,
                    'computed_amount' => $incomeTax,
                    'sort_order' => $sort++,
                ];
            } else {
                $incomeTax = $this->taxSlabService->taxForGross($gross);
                if ($incomeTax > 0) {
                    $lines[] = [
                        'salary_head_id' => $taxHead->id,
                        'head_name' => $taxHead->short_name ?? $taxHead->name,
                        'type' => 'deduction',
                        'amount_type' => 'fixed',
                        'input_value' => $incomeTax,
                        'computed_amount' => $incomeTax,
                        'sort_order' => $sort++,
                    ];
                }
            }
        }

        $loanYear = $payrollYear ?? (int) $processDate->year;
        $loanMonth = $payrollMonth ?? (int) $processDate->month;

        $customAssignmentHeadIds = $hasCustomComponentOverrides
            ? $assignmentMods
                ->pluck('salary_head_id')
                ->map(fn ($id) => (int) $id)
                ->all()
            : [];

        $loanDeductions = $this->loanService->deductionsForPayroll(
            $employee,
            $loanYear,
            $loanMonth
        );
        foreach ($loanDeductions as $loanRow) {
            if ($hasCustomSalary && in_array((int) $loanRow['salary_head_id'], $customAssignmentHeadIds, true)) {
                continue;
            }

            $lines[] = [
                'salary_head_id' => $loanRow['salary_head_id'],
                'head_name' => $loanRow['head_name'],
                'type' => 'deduction',
                'amount_type' => 'fixed',
                'input_value' => $loanRow['amount'],
                'computed_amount' => $loanRow['amount'],
                'sort_order' => $sort++,
            ];
        }

        $deduction = 0.0;
        foreach ($lines as $line) {
            if ($line['type'] === 'deduction') {
                $deduction += $line['computed_amount'];
            }
        }

        $isWithheld = $this->isSalaryWithheld($employee->id, $processDate, $salaryType, $payrollYear, $payrollMonth);

        $net = SalaryStructureCalculator::roundTaka($gross - $deduction);

        return $this->finalizePayrollResult($employee, $salaryType, $payrollYear, $payrollMonth, [
            'basic_salary' => $basic,
            'gross_salary' => $gross,
            'total_deduction' => SalaryStructureCalculator::roundTaka($deduction),
            'net_payable' => $net,
            'pf_employee_contribution' => $pf['employee'],
            'pf_employer_contribution' => $pf['employer'],
            'income_tax' => $incomeTax,
            'loan_deductions' => $loanDeductions,
            'lines' => $lines,
            'grade_label' => $gradeLabel,
            'step_number' => $stepNumber,
            'is_withheld' => $isWithheld,
            'warnings' => $warnings,
        ]);
    }

    /**
     * Preload shared payroll data for a branch run to avoid per-employee query storms.
     *
     * @param  Collection<int, Employee>  $employees
     */
    public function preloadBatch(
        Collection $employees,
        Carbon $processDate,
        string $salaryType,
        int $year,
        int $month,
    ): void {
        $this->clearBatch();
        $this->batchMode = true;

        $employeeIds = $employees->pluck('id')->filter()->values();
        if ($employeeIds->isEmpty()) {
            return;
        }

        $this->batchModificationsByEmployee = SalaryHeadModification::query()
            ->whereIn('employee_id', $employeeIds)
            ->where('is_active', true)
            ->whereDate('effective_from', '<=', $processDate)
            ->orderByDesc('effective_from')
            ->get()
            ->groupBy('employee_id')
            ->map(fn (Collection $rows) => $rows->unique('salary_head_id')->keyBy('salary_head_id'));

        $structureKeys = $employees
            ->filter(fn (Employee $employee) => $employee->payscale_id && $employee->salary_grade_id && $employee->salary_step_id)
            ->map(fn (Employee $employee) => [
                'payscale_id' => $employee->payscale_id,
                'salary_grade_id' => $employee->salary_grade_id,
                'salary_step_id' => $employee->salary_step_id,
            ])
            ->unique(fn (array $key) => "{$key['payscale_id']}-{$key['salary_grade_id']}-{$key['salary_step_id']}")
            ->values();

        if ($structureKeys->isNotEmpty()) {
            $this->batchStructures = SalaryStructure::query()
                ->with(['lines.head', 'grade', 'step'])
                ->where(function ($query) use ($structureKeys) {
                    foreach ($structureKeys as $key) {
                        $query->orWhere(function ($inner) use ($key) {
                            $inner->where('payscale_id', $key['payscale_id'])
                                ->where('salary_grade_id', $key['salary_grade_id'])
                                ->where('salary_step_id', $key['salary_step_id']);
                        });
                    }
                })
                ->get()
                ->keyBy(fn (SalaryStructure $structure) => "{$structure->payscale_id}-{$structure->salary_grade_id}-{$structure->salary_step_id}");
        } else {
            $this->batchStructures = collect();
        }

        $this->batchWithheldEmployeeIds = SalaryWithheld::query()
            ->whereIn('employee_id', $employeeIds)
            ->where('year', $year)
            ->where('month', $month)
            ->where('salary_type', $salaryType)
            ->pluck('employee_id')
            ->mapWithKeys(fn ($id) => [(int) $id => true])
            ->all();

        $this->loanService->preloadDeductionsForPayroll($employeeIds, $year, $month);
    }

    public function clearBatch(): void
    {
        $this->batchMode = false;
        $this->batchModificationsByEmployee = null;
        $this->batchStructures = null;
        $this->batchWithheldEmployeeIds = [];
        $this->loanService->clearDeductionsBatch();
    }

    protected function resolveSalaryStructure(Employee $employee): ?SalaryStructure
    {
        if (! $employee->payscale_id || ! $employee->salary_grade_id || ! $employee->salary_step_id) {
            return null;
        }

        $key = "{$employee->payscale_id}-{$employee->salary_grade_id}-{$employee->salary_step_id}";

        if ($this->batchStructures !== null) {
            return $this->batchStructures->get($key);
        }

        return SalaryStructure::query()
            ->where('payscale_id', $employee->payscale_id)
            ->where('salary_grade_id', $employee->salary_grade_id)
            ->where('salary_step_id', $employee->salary_step_id)
            ->with(['lines.head', 'grade', 'step'])
            ->first();
    }

    protected function isSalaryWithheld(
        int $employeeId,
        Carbon $processDate,
        string $salaryType,
        ?int $payrollYear = null,
        ?int $payrollMonth = null,
    ): bool {
        if ($this->batchMode) {
            return isset($this->batchWithheldEmployeeIds[$employeeId]);
        }

        $year = $payrollYear ?? (int) $processDate->year;
        $month = $payrollMonth ?? (int) $processDate->month;

        return SalaryWithheld::query()
            ->where('employee_id', $employeeId)
            ->where('year', $year)
            ->where('month', $month)
            ->where('salary_type', $salaryType)
            ->exists();
    }

    /**
     * Fixed probation salary — flat gross only; no salary components, PF, tax, or loans.
     *
     * @return array{
     *   basic_salary: float,
     *   gross_salary: float,
     *   total_deduction: float,
     *   net_payable: float,
     *   pf_employee_contribution: float,
     *   pf_employer_contribution: float,
     *   income_tax: float,
     *   loan_deductions: list<array{installment: \App\Models\EmployeeLoanInstallment, loan: \App\Models\EmployeeLoan, amount: float, salary_head_id: int, head_name: string}>,
     *   lines: list<array{salary_head_id: ?int, head_name: string, type: string, amount_type: string, input_value: float, computed_amount: float, sort_order: int}>,
     *   grade_label: ?string,
     *   step_number: ?int,
     *   is_withheld: bool,
     *   warnings: list<string>
     * }
     */
    protected function calculateProbationSalary(
        Employee $employee,
        Carbon $processDate,
        float $probationAmount,
        string $salaryType,
        ?int $payrollYear,
        ?int $payrollMonth,
    ): array {
        return $this->calculateFlatMonthlySalary(
            $employee,
            $processDate,
            $probationAmount,
            $salaryType,
            'Probation Salary',
            $probationAmount > 0 ? 'Probation salary only — no salary components or deductions.' : null,
            $payrollYear,
            $payrollMonth,
        );
    }

    protected function calculateFixedSalary(
        Employee $employee,
        Carbon $processDate,
        float $fixedAmount,
        string $salaryType,
        ?int $payrollYear = null,
        ?int $payrollMonth = null,
    ): array {
        return $this->calculateFlatMonthlySalary(
            $employee,
            $processDate,
            $fixedAmount,
            $salaryType,
            'Fixed Salary',
            $fixedAmount > 0 ? 'Fixed salary only — no grade structure, components, PF, or tax.' : null,
            $payrollYear,
            $payrollMonth,
            includeLoans: true,
        );
    }

    /**
     * @return array{
     *   basic_salary: float,
     *   gross_salary: float,
     *   total_deduction: float,
     *   net_payable: float,
     *   pf_employee_contribution: float,
     *   pf_employer_contribution: float,
     *   income_tax: float,
     *   loan_deductions: list<array{installment: \App\Models\EmployeeLoanInstallment, loan: \App\Models\EmployeeLoan, amount: float, salary_head_id: int, head_name: string}>,
     *   lines: list<array{salary_head_id: ?int, head_name: string, type: string, amount_type: string, input_value: float, computed_amount: float, sort_order: int}>,
     *   grade_label: ?string,
     *   step_number: ?int,
     *   is_withheld: bool,
     *   warnings: list<string>
     * }
     */
    protected function calculateFlatMonthlySalary(
        Employee $employee,
        Carbon $processDate,
        float $amount,
        string $salaryType,
        string $headLabel,
        ?string $warningNote,
        ?int $payrollYear = null,
        ?int $payrollMonth = null,
        bool $includeLoans = false,
    ): array {
        $warnings = $warningNote ? [$warningNote] : [];
        $sort = 0;
        $amount = SalaryStructureCalculator::roundTaka($amount);
        // Flat Fixed/Probation pay is an "Others" earning only — never populate Basic.
        $gross = $amount;

        $lines = [[
            'salary_head_id' => null,
            'head_name' => $headLabel,
            'type' => 'earning',
            'amount_type' => 'fixed',
            'input_value' => $amount,
            'computed_amount' => $amount,
            'sort_order' => $sort++,
        ]];

        $pf = ['employee' => 0.0, 'employer' => 0.0];
        $incomeTax = 0.0;
        $loanDeductions = [];
        $deduction = 0.0;

        if ($includeLoans) {
            $loanYear = $payrollYear ?? (int) $processDate->year;
            $loanMonth = $payrollMonth ?? (int) $processDate->month;
            $loanDeductions = $this->loanService->deductionsForPayroll(
                $employee,
                $loanYear,
                $loanMonth
            );

            foreach ($loanDeductions as $loanRow) {
                $lines[] = [
                    'salary_head_id' => $loanRow['salary_head_id'],
                    'head_name' => $loanRow['head_name'],
                    'type' => 'deduction',
                    'amount_type' => 'fixed',
                    'input_value' => $loanRow['amount'],
                    'computed_amount' => $loanRow['amount'],
                    'sort_order' => $sort++,
                ];
                $deduction += (float) $loanRow['amount'];
            }
        }

        $isWithheld = $this->isSalaryWithheld($employee->id, $processDate, $salaryType, $payrollYear, $payrollMonth);

        $result = [
            'basic_salary' => 0.0,
            'gross_salary' => $gross,
            'total_deduction' => SalaryStructureCalculator::roundTaka($deduction),
            'net_payable' => SalaryStructureCalculator::roundTaka($gross - $deduction),
            'pf_employee_contribution' => $pf['employee'],
            'pf_employer_contribution' => $pf['employer'],
            'income_tax' => $incomeTax,
            'loan_deductions' => $loanDeductions,
            'lines' => $lines,
            'grade_label' => $headLabel,
            'step_number' => null,
            'is_withheld' => $isWithheld,
            'warnings' => $warnings,
        ];

        return $isWithheld ? $this->zeroOutWithheldPayroll($result) : $result;
    }

    /**
     * Bonus/arrear: earnings only (no PF/tax slab in this pass).
     *
     * @return array{
     *   basic_salary: float,
     *   gross_salary: float,
     *   total_deduction: float,
     *   net_payable: float,
     *   pf_employee_contribution: float,
     *   pf_employer_contribution: float,
     *   income_tax: float,
     *   lines: list<array{salary_head_id: ?int, head_name: string, type: string, amount_type: string, input_value: float, computed_amount: float, sort_order: int}>,
     *   grade_label: ?string,
     *   step_number: ?int,
     *   warnings: list<string>
     * }
     */
    protected function calculateWithoutStatutory(
        Employee $employee,
        Carbon $processDate,
        string $salaryType,
        ?int $payrollYear = null,
        ?int $payrollMonth = null,
    ): array {
        $result = $this->calculateForEmployee($employee, $processDate, 'salary', $payrollYear, $payrollMonth);
        // Strip statutory lines for non-salary types — reuse core earnings only
        $earningLines = array_values(array_filter(
            $result['lines'],
            fn ($line) => $line['type'] === 'earning'
        ));

        $gross = SalaryStructureCalculator::roundTaka(array_sum(array_column($earningLines, 'computed_amount')));
        $isWithheld = $this->isSalaryWithheld($employee->id, $processDate, $salaryType, $payrollYear, $payrollMonth);

        $bonusResult = [
            'basic_salary' => $result['basic_salary'],
            'gross_salary' => $gross,
            'total_deduction' => 0.0,
            'net_payable' => $gross,
            'pf_employee_contribution' => 0.0,
            'pf_employer_contribution' => 0.0,
            'income_tax' => 0.0,
            'loan_deductions' => [],
            'lines' => $earningLines,
            'grade_label' => $result['grade_label'],
            'step_number' => $result['step_number'],
            'is_withheld' => $isWithheld,
            'warnings' => $result['warnings'],
        ];

        return $isWithheld ? $this->zeroOutWithheldPayroll($bonusResult) : $bonusResult;
    }

    /**
     * @return Collection<int, SalaryHead>
     */
    protected function activeComponentHeads(): Collection
    {
        if ($this->activeComponentHeads === null) {
            $this->activeComponentHeads = SalaryHead::query()
                ->where('is_active', true)
                ->where('is_basic_head', false)
                ->where('is_arrear_head', false)
                ->where('is_pf_head', false)
                ->where('is_income_tax_head', false)
                ->where('is_loan_head', false)
                ->orderBy('sort_order')
                ->orderBy('name')
                ->get();
        }

        return $this->activeComponentHeads;
    }

    public function resolveBasicHead(): SalaryHead
    {
        if ($this->basicHead === null) {
            $this->basicHead = SalaryHead::query()
                ->where('is_basic_head', true)
                ->first();

            if ($this->basicHead === null) {
                $this->basicHead = SalaryHead::query()->firstOrCreate(
                    ['code' => 'BASIC'],
                    [
                        'name' => 'Basic Salary',
                        'short_name' => 'Basic',
                        'type' => 'earning',
                        'default_amount_type' => 'fixed',
                        'default_amount' => 0,
                        'sort_order' => 0,
                        'is_active' => true,
                        'is_basic_head' => true,
                        'is_taxable_head' => true,
                        'is_gross_pay_head' => true,
                        'is_bonus_head' => true,
                    ]
                );
                if (! $this->basicHead->is_basic_head) {
                    $this->basicHead->update(['is_basic_head' => true]);
                }
            }
        }

        return $this->basicHead;
    }

    protected function resolvePfHead(): SalaryHead
    {
        if ($this->pfHead === null) {
            $this->pfHead = SalaryHead::query()
                ->where('code', StatutoryDeductionHeadsService::PF_CODE)
                ->first();

            if ($this->pfHead === null) {
                app(StatutoryDeductionHeadsService::class)->seed();
                $this->pfHead = SalaryHead::query()
                    ->where('code', StatutoryDeductionHeadsService::PF_CODE)
                    ->firstOrFail();
            }
        }

        return $this->pfHead;
    }

    protected function resolveTaxHead(): SalaryHead
    {
        if ($this->taxHead === null) {
            $this->taxHead = SalaryHead::query()
                ->where('code', StatutoryDeductionHeadsService::TAX_CODE)
                ->first();

            if ($this->taxHead === null) {
                app(StatutoryDeductionHeadsService::class)->seed();
                $this->taxHead = SalaryHead::query()
                    ->where('code', StatutoryDeductionHeadsService::TAX_CODE)
                    ->firstOrFail();
            }
        }

        return $this->taxHead;
    }

    protected function isStatutoryHead(SalaryHead $head): bool
    {
        return $head->is_pf_head || $head->is_income_tax_head || $head->is_loan_head;
    }

    /**
     * @return array{salary_head_id: int, head_name: string, type: string, amount_type: string, input_value: float, computed_amount: float, sort_order: int}
     */
    protected function buildComponentLine(
        SalaryHead $head,
        string $amountType,
        float $inputValue,
        float $basic,
        int $sortOrder
    ): array {
        $computed = SalaryStructureCalculator::computeLineAmount(
            $head,
            $amountType,
            $inputValue,
            $basic
        );

        return [
            'salary_head_id' => $head->id,
            'head_name' => $head->short_name ?? $head->name,
            'type' => $head->type,
            'amount_type' => $amountType,
            'input_value' => $inputValue,
            'computed_amount' => $computed,
            'sort_order' => $sortOrder,
        ];
    }

    /**
     * Preview value for a single head (modification screen).
     */
    public function previewHeadValue(Employee $employee, SalaryHead $head, Carbon $asOfDate): array
    {
        $calc = $this->calculateForEmployee($employee, $asOfDate);
        $basic = $calc['basic_salary'];

        foreach ($calc['lines'] as $line) {
            if ($line['salary_head_id'] === $head->id) {
                return [
                    'amount_type' => $line['amount_type'],
                    'amount' => (string) $line['input_value'],
                    'computed' => $line['computed_amount'],
                    'basic_salary' => $basic,
                ];
            }
        }

        $amountType = $head->default_amount_type;
        $inputValue = (float) $head->default_amount;
        $computed = SalaryStructureCalculator::computeLineAmount($head, $amountType, $inputValue, $basic);

        return [
            'amount_type' => $amountType,
            'amount' => (string) $inputValue,
            'computed' => $computed,
            'basic_salary' => $basic,
        ];
    }

    /**
     * @return Collection<int, SalaryHeadModification>
     */
    protected function activeAssignmentModifications(int $employeeId, Carbon $asOfDate): Collection
    {
        if ($this->batchModificationsByEmployee !== null) {
            return $this->batchModificationsByEmployee
                ->get($employeeId, collect())
                ->filter(fn (SalaryHeadModification $mod) => $mod->reason === EmployeeSalaryAssignmentService::ASSIGNMENT_REASON)
                ->values();
        }

        return SalaryHeadModification::query()
            ->with('head')
            ->where('employee_id', $employeeId)
            ->where('is_active', true)
            ->where('reason', EmployeeSalaryAssignmentService::ASSIGNMENT_REASON)
            ->whereDate('effective_from', '<=', $asOfDate)
            ->orderByDesc('effective_from')
            ->get()
            ->unique('salary_head_id')
            ->values();
    }

    /**
     * @return Collection<int, SalaryHeadModification>
     */
    protected function activeModifications(int $employeeId, Carbon $asOfDate): Collection
    {
        if ($this->batchModificationsByEmployee !== null) {
            return $this->batchModificationsByEmployee->get($employeeId, collect());
        }

        return SalaryHeadModification::query()
            ->where('employee_id', $employeeId)
            ->where('is_active', true)
            ->whereDate('effective_from', '<=', $asOfDate)
            ->orderByDesc('effective_from')
            ->get()
            ->unique('salary_head_id')
            ->keyBy('salary_head_id');
    }

    /**
     * @param  array<string, mixed>  $result
     * @return array<string, mixed>
     */
    protected function finalizePayrollResult(
        Employee $employee,
        string $salaryType,
        ?int $payrollYear,
        ?int $payrollMonth,
        array $result,
    ): array {
        if ($salaryType !== 'salary' || ! $payrollYear || ! $payrollMonth) {
            return ($result['is_withheld'] ?? false)
                ? $this->zeroOutWithheldPayroll($result)
                : $result;
        }

        $proration = $this->separationPayrollService->resolveForPayrollMonth($employee, $payrollYear, $payrollMonth);

        if (! $proration['eligible']) {
            $result['warnings'][] = 'Employee has no payable days in this salary month due to separation timing.';
            $result['basic_salary'] = 0.0;
            $result['gross_salary'] = 0.0;
            $result['total_deduction'] = 0.0;
            $result['net_payable'] = 0.0;
            $result['pf_employee_contribution'] = 0.0;
            $result['pf_employer_contribution'] = 0.0;
            $result['income_tax'] = 0.0;
            $result['loan_deductions'] = [];
            $result['lines'] = [];

            return $result;
        }

        if ($proration['factor'] >= 1.0) {
            return ($result['is_withheld'] ?? false)
                ? $this->zeroOutWithheldPayroll($result)
                : $result;
        }

        $result = $this->scalePayrollResultBySeparationFactor($result, $proration);

        return ($result['is_withheld'] ?? false)
            ? $this->zeroOutWithheldPayroll($result)
            : $result;
    }

    /**
     * Withheld salary is not payable and must not accrue PF, tax, loans, or sheet components.
     *
     * @param  array<string, mixed>  $result
     * @return array<string, mixed>
     */
    protected function zeroOutWithheldPayroll(array $result): array
    {
        return array_merge($result, [
            'basic_salary' => 0.0,
            'gross_salary' => 0.0,
            'total_deduction' => 0.0,
            'net_payable' => 0.0,
            'pf_employee_contribution' => 0.0,
            'pf_employer_contribution' => 0.0,
            'income_tax' => 0.0,
            'loan_deductions' => [],
            'lines' => [],
        ]);
    }

    /**
     * @param  array<string, mixed>  $result
     * @param  array<string, mixed>  $proration
     * @return array<string, mixed>
     */
    protected function scalePayrollResultBySeparationFactor(array $result, array $proration): array
    {
        $factor = (float) $proration['factor'];
        $taxHead = $this->resolveTaxHead();
        $taxHeadId = (int) $taxHead->id;
        $welfareHeadIds = $this->welfareHeadIds();

        $scaledLines = [];
        $maxSort = 0;

        foreach ($result['lines'] as $line) {
            $headId = (int) ($line['salary_head_id'] ?? 0);
            $maxSort = max($maxSort, (int) ($line['sort_order'] ?? 0));

            // Tax is recomputed on the prorated gross — drop the full-month tax line here.
            if ($headId === $taxHeadId || $this->lineLooksLikeIncomeTax($line)) {
                continue;
            }

            // Staff welfare (and similar) always deduct the full monthly amount.
            if ($headId > 0 && in_array($headId, $welfareHeadIds, true)) {
                $scaledLines[] = $line;

                continue;
            }

            $scaled = $line;
            $scaled['computed_amount'] = SalaryStructureCalculator::roundTaka((float) $line['computed_amount'] * $factor);
            if (($line['amount_type'] ?? '') === 'fixed') {
                $scaled['input_value'] = SalaryStructureCalculator::roundTaka((float) $line['input_value'] * $factor);
            }
            $scaledLines[] = $scaled;
        }

        $gross = 0.0;
        foreach ($scaledLines as $line) {
            if ($line['type'] === 'earning') {
                $gross += (float) $line['computed_amount'];
            }
        }
        $gross = SalaryStructureCalculator::roundTaka($gross);

        $incomeTax = $this->taxSlabService->taxForGross($gross);
        if ($incomeTax > 0) {
            $scaledLines[] = [
                'salary_head_id' => $taxHeadId,
                'head_name' => $taxHead->short_name ?? $taxHead->name,
                'type' => 'deduction',
                'amount_type' => 'fixed',
                'input_value' => $incomeTax,
                'computed_amount' => $incomeTax,
                'sort_order' => $maxSort + 1,
            ];
        }

        $deduction = 0.0;
        $pfEmployee = 0.0;
        foreach ($scaledLines as $line) {
            if ($line['type'] === 'deduction') {
                $deduction += (float) $line['computed_amount'];
            }
            if ($line['type'] === 'deduction' && $this->lineLooksLikePf($line)) {
                $pfEmployee += (float) $line['computed_amount'];
            }
        }

        $gross = SalaryStructureCalculator::roundTaka($gross);
        $deduction = SalaryStructureCalculator::roundTaka($deduction);

        $loanDeductions = [];
        foreach ($result['loan_deductions'] ?? [] as $loanRow) {
            $loanDeductions[] = array_merge($loanRow, [
                'amount' => SalaryStructureCalculator::roundTaka((float) $loanRow['amount'] * $factor),
            ]);
        }

        $net = SalaryStructureCalculator::roundTaka($gross - $deduction);

        $warnings = $result['warnings'] ?? [];
        if (! empty($proration['note'])) {
            $warnings[] = (string) $proration['note'];
        }

        $basic = SalaryStructureCalculator::roundTaka((float) ($result['basic_salary'] ?? 0) * $factor);

        return array_merge($result, [
            'basic_salary' => $basic,
            'gross_salary' => $gross,
            'total_deduction' => $deduction,
            'net_payable' => $net,
            'pf_employee_contribution' => SalaryStructureCalculator::roundTaka($pfEmployee),
            'pf_employer_contribution' => SalaryStructureCalculator::roundTaka((float) ($result['pf_employer_contribution'] ?? 0) * $factor),
            'income_tax' => SalaryStructureCalculator::roundTaka($incomeTax),
            'loan_deductions' => $loanDeductions,
            'lines' => array_values($scaledLines),
            'warnings' => $warnings,
            'payable_days' => $proration['payable_days'],
            'days_in_month' => $proration['days_in_month'],
            'separation_proration_factor' => $factor,
            'payroll_remark' => $proration['payroll_remark'] ?? $proration['note'] ?? null,
        ]);
    }

    /**
     * @return list<int>
     */
    protected function welfareHeadIds(): array
    {
        return SalaryHead::query()
            ->where('is_active', true)
            ->where(function ($q) {
                $q->where('is_welfare', true)
                    ->orWhere('name', 'like', '%welfare%')
                    ->orWhere('short_name', 'like', '%welfare%');
            })
            ->pluck('id')
            ->map(fn ($id) => (int) $id)
            ->all();
    }

    /**
     * @param  array<string, mixed>  $line
     */
    protected function lineLooksLikeIncomeTax(array $line): bool
    {
        $name = strtolower((string) ($line['head_name'] ?? ''));

        return $name === 'tax'
            || str_contains($name, 'income tax')
            || (str_contains($name, 'tax') && ! str_contains($name, 'loan'));
    }

    /**
     * @param  array<string, mixed>  $line
     */
    protected function lineLooksLikePf(array $line): bool
    {
        $name = strtolower((string) ($line['head_name'] ?? ''));

        return $name === 'pf'
            || str_contains($name, 'provident')
            || (str_starts_with($name, 'pf') && ! str_contains($name, 'loan'));
    }
}
