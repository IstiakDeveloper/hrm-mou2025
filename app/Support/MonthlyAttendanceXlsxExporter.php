<?php

namespace App\Support;

use Illuminate\Http\Response;
use Shuchkin\SimpleXLSXGen;

class MonthlyAttendanceXlsxExporter
{
    private const STATUS_CODES = [
        'present' => 'P',
        'absent' => 'A',
        'late' => 'L',
        'half_day' => 'H',
        'leave' => 'LV',
        'on_duty' => 'OD',
        'holiday' => 'HL',
        'weekend' => 'W',
    ];

    /**
     * @param  array<string, mixed>  $data
     */
    public static function download(string $filename, array $data): Response
    {
        $xlsx = self::buildWorkbook($data);

        $path = tempnam(sys_get_temp_dir(), 'monthly-attendance-xlsx-');
        if ($path === false) {
            abort(500, 'Could not create export file.');
        }

        $xlsx->saveAs($path);
        $content = file_get_contents($path);
        @unlink($path);

        return response($content, 200, [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'Content-Disposition' => 'attachment; filename="'.$filename.'"',
        ]);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function buildWorkbook(array $data): SimpleXLSXGen
    {
        $rows = [];
        $companyName = (string) ($data['companyName'] ?? config('payroll_reports.company_name', 'Mousumi'));
        $companyAddress = (string) ($data['companyAddress'] ?? config('payroll_reports.company_address', ''));
        $monthLabel = (string) ($data['month'] ?? '');
        $daysInMonth = (int) ($data['daysInMonth'] ?? 31);

        $filterParts = [];
        if (! empty($data['branchName'])) {
            $filterParts[] = 'Branch: '.$data['branchName'];
        }
        if (! empty($data['departmentName'])) {
            $filterParts[] = 'Department: '.$data['departmentName'];
        }
        if (! empty($data['projectName'])) {
            $filterParts[] = 'Project: '.$data['projectName'];
        }
        if (! empty($data['generatedAt'])) {
            $filterParts[] = 'Generated: '.$data['generatedAt'];
        }
        $metaLine = implode(' | ', $filterParts);

        $rows[] = ['<style font-size="14"><b>'.self::esc($companyName).'</b></style>'];
        if ($companyAddress !== '') {
            $rows[] = [self::esc($companyAddress)];
        }
        $rows[] = ['<b>Monthly Attendance Report — '.self::esc($monthLabel).'</b>'];
        if ($metaLine !== '') {
            $rows[] = [self::esc($metaLine)];
        }
        $rows[] = ['Legend: P = Present | A = Absent | L = Late | H = Half Day | LV = Leave | OD = On Duty | HL = Holiday | W = Weekend | - = No Record'];
        $rows[] = [];

        $header = ['<b>SL</b>', '<b>Employee ID</b>', '<b>Employee Name</b>', '<b>Designation</b>', '<b>Department</b>', '<b>Branch</b>'];
        for ($day = 1; $day <= $daysInMonth; $day++) {
            $header[] = '<b>'.$day.'</b>';
        }
        foreach (['P', 'A', 'L', 'H', 'LV', 'OD', 'HL', 'W'] as $sumCol) {
            $header[] = '<b>'.$sumCol.'</b>';
        }
        $rows[] = $header;

        $employees = $data['employees'] ?? [];
        $sl = 1;
        foreach ($employees as $employeeData) {
            $employee = $employeeData['employee'];
            $summary = $employeeData['summary'] ?? [];
            $dailyStatus = $employeeData['dailyStatus'] ?? [];

            $row = [
                $sl++,
                self::esc((string) ($employee->employee_id ?? '')),
                self::esc((string) ($employee->name_en ?? $employee->full_name_en ?? '')),
                self::esc((string) ($employee->designation->name ?? '')),
                self::esc((string) ($employee->department->name ?? '')),
                self::esc((string) ($employee->branch->name ?? '')),
            ];

            for ($day = 1; $day <= $daysInMonth; $day++) {
                $status = $dailyStatus[$day]['status'] ?? null;
                $code = $status ? (self::STATUS_CODES[$status] ?? '-') : '-';
                $row[] = $code;
            }

            $row[] = (int) ($summary['present'] ?? 0);
            $row[] = (int) ($summary['absent'] ?? 0);
            $row[] = (int) ($summary['late'] ?? 0);
            $row[] = (int) ($summary['half_day'] ?? 0);
            $row[] = (int) ($summary['leave'] ?? 0);
            $row[] = (int) ($summary['on_duty'] ?? 0);
            $row[] = (int) ($summary['holiday'] ?? 0);
            $row[] = (int) ($summary['weekend'] ?? 0);

            $rows[] = $row;
        }

        if ($sl === 1) {
            $rows[] = ['No employees found with the current filters.'];
        }

        $totalCols = 6 + $daysInMonth + 8;
        $lastColLetter = self::colLetter($totalCols);

        $xlsx = SimpleXLSXGen::fromArray($rows, 'Monthly Attendance');

        $rowCursor = 1;
        $xlsx->mergeCells("A{$rowCursor}:{$lastColLetter}{$rowCursor}");
        $rowCursor++;
        if ($companyAddress !== '') {
            $xlsx->mergeCells("A{$rowCursor}:{$lastColLetter}{$rowCursor}");
            $rowCursor++;
        }
        $xlsx->mergeCells("A{$rowCursor}:{$lastColLetter}{$rowCursor}");
        $rowCursor++;
        if ($metaLine !== '') {
            $xlsx->mergeCells("A{$rowCursor}:{$lastColLetter}{$rowCursor}");
            $rowCursor++;
        }
        $xlsx->mergeCells("A{$rowCursor}:{$lastColLetter}{$rowCursor}");

        $xlsx->setColWidth(1, 6);
        $xlsx->setColWidth(2, 14);
        $xlsx->setColWidth(3, 24);
        $xlsx->setColWidth(4, 20);
        $xlsx->setColWidth(5, 18);
        $xlsx->setColWidth(6, 18);
        for ($col = 7; $col <= 6 + $daysInMonth; $col++) {
            $xlsx->setColWidth($col, 4.5);
        }
        for ($col = 7 + $daysInMonth; $col <= $totalCols; $col++) {
            $xlsx->setColWidth($col, 5.5);
        }

        return $xlsx;
    }

    protected static function colLetter(int $index): string
    {
        $letter = '';
        while ($index > 0) {
            $mod = ($index - 1) % 26;
            $letter = chr(65 + $mod).$letter;
            $index = intdiv($index - $mod - 1, 26);
        }

        return $letter;
    }

    protected static function esc(string $value): string
    {
        return htmlspecialchars($value, ENT_QUOTES | ENT_XML1, 'UTF-8');
    }
}
