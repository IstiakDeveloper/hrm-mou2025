<?php

namespace App\Support;

use Illuminate\Http\Response;
use Shuchkin\SimpleXLSXGen;

class LeaveReportXlsxExporter
{
    public static function download(array $report): Response
    {
        $workbook = SimpleXLSXGen::create()->setDefaultFont('Calibri')->setDefaultFontSize(11);
        $summary = $report['summary'];
        $ledger = $report['ledger'];
        $header = self::header($report);
        $summaryRows = [...$header, self::headings([
            'SL', 'Employee ID', 'Employee Name', 'Designation', 'Branch', 'Project', 'Department',
            'Paid Days', 'Unpaid Days', 'Total Approved Days', 'Available Paid Days ('.$report['balanceYear'].')',
        ])];
        $ledgerRows = [...$header, self::headings(['Employee ID', 'Employee Name', 'Branch', 'Date', 'Leave Type', 'Pay Status', 'Days', 'Application Ref'])];

        $employees = $summary['rows'] ?? [$ledger['employee'] + $ledger['totals'] + ['number' => 1]];
        $branch = null;
        foreach ($employees as $employee) {
            if ($summary && $branch !== $employee['branch_key']) {
                $branch = $employee['branch_key'];
                $summaryRows[] = ['<b><raw>'.SimpleXLSXGen::esc($employee['branch']).'</raw></b>'];
            }
            $summaryRows[] = [
                $employee['number'], self::text($employee['employee_code']), self::text($employee['name']), self::text($employee['designation']),
                self::text($employee['branch']), self::text($employee['project']), self::text($employee['department']), ...self::totals($employee),
            ];
            if ($summary && $summary['branches'][$branch]['last_number'] === $employee['number']) {
                $summaryRows[] = ['<b>Branch Subtotal</b>', '', '', '', '', '', '', ...self::totals($summary['branches'][$branch]['totals'])];
            }

            $dates = $summary ? $summary['ledgerDates'][$employee['id']] : $ledger['dates'];
            foreach ($dates as $date) {
                $ledgerRows[] = [
                    self::text($employee['employee_code']), self::text($employee['name']), self::text($employee['branch']),
                    $date['date'], self::text($date['type']), $date['paid'] ? 'Paid' : 'Unpaid', $date['days'], self::text('#'.$date['application_id']),
                ];
            }
        }
        $summaryRows[] = [$summary ? '<b>Grand Total</b>' : '<b>Total</b>', '', '', '', '', '', '', ...self::totals($summary['totals'] ?? $ledger['totals'])];

        $lastDateRow = count($ledgerRows);
        if ($lastDateRow === count($header) + 1) {
            $ledgerRows[] = ['No approved leave dates in this period.'];
        }
        if ($ledger) {
            $ledgerRows[] = ['<b>Total Approved Days</b>', '', '', '', '', '', $ledger['totals']['approved']];
            $ledgerRows[] = [];
            $ledgerRows[] = self::headings(['Year', 'Leave Type', 'Pay Status', 'Allocated Days', 'Used in Selected Period', 'Available Paid Days']);
            foreach ($ledger['balances'] as $balance) {
                $missing = $balance['paid'] ? 'Not allocated' : '—';
                $ledgerRows[] = [
                    $balance['year'], self::text($balance['type']), $balance['paid'] ? 'Paid' : 'Unpaid',
                    $balance['allocated'] ?? $missing, $balance['used'], $balance['available'] ?? $missing,
                ];
            }
        }

        self::addSheet($workbook, 'Summary', $summaryRows, [16, 17, 32, 25, 26, 25, 25, 13, 14, 22, 27], 'K', count($header));
        self::addSheet($workbook, 'Leave Ledger', $ledgerRows, [17, 32, 27, 17, 25, 21, 13, 19], 'H', count($header));
        if ($lastDateRow > count($header) + 1) {
            $workbook->autoFilter('A'.(count($header) + 1).':H'.$lastDateRow);
        }

        return response((string) $workbook, 200, [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'Content-Disposition' => 'attachment; filename="'.$report['filename'].'.xlsx"',
        ]);
    }

    private static function header(array $report): array
    {
        $filters = [];
        foreach ($report['filterLabels'] as $label => $value) {
            $filters[] = $label.': '.$value;
        }

        return [
            ['<b><center><raw>'.SimpleXLSXGen::esc($report['companyName']).'</raw></center></b>'],
            [self::text($report['companyAddress'])],
            ['<b><center>'.$report['title'].'</center></b>'],
            [self::text($report['period'].' | Stored balance for '.$report['balanceYear'])],
            [self::text(implode(' | ', $filters))],
        ];
    }

    private static function headings(array $headings): array
    {
        return array_map(fn (string $label) => '<b><center><style bgcolor="#E2E8F0">'.$label.'</style></center></b>', $headings);
    }

    private static function totals(array $row): array
    {
        return [$row['paid'], $row['unpaid'], $row['approved'], $row['available'] ?? 'Not allocated'];
    }

    private static function text(?string $value): string
    {
        return SimpleXLSXGen::raw($value ?? '');
    }

    private static function addSheet(SimpleXLSXGen $workbook, string $name, array $rows, array $widths, string $lastColumn, int $headingCount): void
    {
        $workbook->addSheet($rows, $name)->freezePanes('A'.($headingCount + 2));
        foreach ($widths as $index => $width) {
            $workbook->setColWidth($index + 1, $width);
        }
        for ($row = 1; $row <= $headingCount; $row++) {
            $workbook->mergeCells('A'.$row.':'.$lastColumn.$row);
        }
    }
}
