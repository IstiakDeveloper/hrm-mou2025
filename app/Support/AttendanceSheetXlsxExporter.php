<?php

namespace App\Support;

use Carbon\Carbon;
use Illuminate\Http\Response;
use Illuminate\Support\Str;
use Shuchkin\SimpleXLSXGen;

class AttendanceSheetXlsxExporter
{
    /**
     * @param  array<string, mixed>  $attendanceData
     * @param  array<string, mixed>  $meta
     */
    public static function download(string $filename, array $attendanceData, array $meta): Response
    {
        $xlsx = self::buildWorkbook($attendanceData, $meta);

        $path = tempnam(sys_get_temp_dir(), 'attendance-xlsx-');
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
     * @param  array<string, mixed>  $attendanceData
     * @param  array<string, mixed>  $meta
     */
    protected static function buildWorkbook(array $attendanceData, array $meta): SimpleXLSXGen
    {
        $rows = [];
        $companyName = (string) ($meta['companyName'] ?? config('payroll_reports.company_name', 'MOUSUMI'));
        $companyAddress = (string) ($meta['companyAddress'] ?? config('payroll_reports.company_address', ''));
        $title = (string) ($meta['title'] ?? 'Daily Attendance Sheet Report');
        $startDate = (string) ($meta['startDate'] ?? '');
        $endDate = (string) ($meta['endDate'] ?? '');
        $periodLabel = $startDate && $endDate
            ? Carbon::parse($startDate)->format('d M, Y').' to '.Carbon::parse($endDate)->format('d M, Y')
            : '';

        $filterParts = [];
        if (! empty($meta['branchName'])) {
            $filterParts[] = 'Branch: '.$meta['branchName'];
        }
        if (! empty($meta['departmentName'])) {
            $filterParts[] = 'Department: '.$meta['departmentName'];
        } elseif (! empty($meta['excludedDepartments']) && is_array($meta['excludedDepartments'])) {
            $filterParts[] = 'Excluded Depts: '.implode(', ', $meta['excludedDepartments']);
        }
        $filterLine = implode(' | ', $filterParts);

        $rows[] = ['<style font-size="14"><b>'.self::esc($companyName).'</b></style>'];
        if ($companyAddress !== '') {
            $rows[] = [self::esc($companyAddress)];
        }
        $rows[] = ['<b>'.self::esc($title).'</b>'];
        if ($periodLabel !== '') {
            $rows[] = ['Period: '.self::esc($periodLabel).($filterLine !== '' ? ' | '.self::esc($filterLine) : '')];
        }

        $summary = $attendanceData['summary'] ?? [];
        $overall = $summary['overall_stats'] ?? [];
        $rows[] = [
            '<b>Summary:</b> Days: '.(int) ($summary['total_days'] ?? 0)
            .' | Working Days: '.(int) ($summary['total_working_days'] ?? 0)
            .' | Records: '.(int) ($summary['total_attendance_records'] ?? 0)
            .' | Present: '.(int) ($overall['present'] ?? 0)
            .' | Late: '.(int) ($overall['late'] ?? 0)
            .' | Absent: '.(int) ($overall['absent'] ?? 0)
            .' | Leave: '.(int) ($overall['leave'] ?? 0)
            .' | Movements: '.(int) ($summary['total_movements'] ?? 0),
        ];
        $rows[] = [];

        $headers = [
            'SL',
            'Date',
            'Day Type',
            'Employee ID',
            'Employee Name',
            'Designation',
            'Department',
            'Branch',
            'Check In',
            'Check Out',
            'Status',
            'Device',
            'Movement Details',
            'Remarks',
        ];

        $rows[] = array_map(fn (string $h) => '<style bgcolor="#F1F5F9" border="thin"><b>'.self::esc($h).'</b></style>', $headers);

        $dateRange = $attendanceData['dateRange'] ?? [];
        $attendanceByDate = $attendanceData['attendanceByDate'] ?? collect();
        $sl = 1;

        foreach ($dateRange as $date) {
            $dateData = is_array($attendanceByDate) ? ($attendanceByDate[$date] ?? null) : $attendanceByDate->get($date);
            $isWeekend = (bool) ($dateData['is_weekend'] ?? false);
            $isHoliday = (bool) ($dateData['is_holiday'] ?? false);
            $holiday = $dateData['holiday'] ?? null;
            $dayType = $isHoliday
                ? ('Holiday'.($holiday?->title ? ': '.$holiday->title : ''))
                : ($isWeekend ? 'Weekend' : 'Working Day');
            $attendances = $dateData['attendances'] ?? collect();
            $dateFormatted = Carbon::parse($date)->format('d M Y (D)');

            if (count($attendances) === 0) {
                $rows[] = [
                    '',
                    self::esc($dateFormatted),
                    self::esc($dayType),
                    '-',
                    'No attendance records',
                    '',
                    '',
                    '',
                    '',
                    '',
                    '',
                    '',
                    '',
                    '',
                ];
                continue;
            }

            foreach ($attendances as $attendance) {
                $emp = $attendance->employee;
                $movementText = self::formatMovementText($attendance);
                $remarksParts = [];
                if (! empty($attendance->auto_remarks)) {
                    $remarksParts[] = 'Auto: '.$attendance->auto_remarks;
                }
                if (! empty($attendance->remarks)) {
                    $remarksParts[] = 'Manual: '.$attendance->remarks;
                }

                $rows[] = [
                    $sl++,
                    self::esc($dateFormatted),
                    self::esc($dayType),
                    self::esc((string) ($emp->employee_id ?? '')),
                    self::esc((string) ($emp->name_en ?? $emp->full_name_en ?? '')),
                    self::esc((string) ($emp->designation->name ?? 'N/A')),
                    self::esc((string) ($emp->department->name ?? 'N/A')),
                    self::esc((string) ($emp->branch->name ?? 'N/A')),
                    self::esc((string) ($attendance->check_in_formatted ?? '-')),
                    self::esc((string) ($attendance->check_out_formatted ?? '-')),
                    self::esc(ucfirst(str_replace('_', ' ', (string) $attendance->status))),
                    self::esc((string) ($attendance->device->name ?? 'Manual')),
                    self::esc($movementText),
                    self::esc(implode(' | ', $remarksParts) ?: '-'),
                ];
            }
        }

        $xlsx = SimpleXLSXGen::fromArray($rows, 'Attendance Sheet');
        $xlsx->mergeCells('A1:N1');
        $rowCursor = 2;
        if ($companyAddress !== '') {
            $xlsx->mergeCells("A{$rowCursor}:N{$rowCursor}");
            $rowCursor++;
        }
        $xlsx->mergeCells("A{$rowCursor}:N{$rowCursor}");
        $rowCursor++;
        if ($periodLabel !== '') {
            $xlsx->mergeCells("A{$rowCursor}:N{$rowCursor}");
            $rowCursor++;
        }
        $xlsx->mergeCells("A{$rowCursor}:N{$rowCursor}");

        $widths = [
            1 => 6,
            2 => 16,
            3 => 16,
            4 => 14,
            5 => 26,
            6 => 20,
            7 => 20,
            8 => 20,
            9 => 12,
            10 => 12,
            11 => 12,
            12 => 14,
            13 => 36,
            14 => 28,
        ];
        foreach ($widths as $col => $width) {
            $xlsx->setColWidth($col, $width);
        }

        return $xlsx;
    }

    protected static function formatMovementText(object $attendance): string
    {
        if (empty($attendance->has_movement)) {
            return 'No Movement';
        }

        if (! empty($attendance->multiple_movements) && ! empty($attendance->movements)) {
            $parts = [];
            foreach ($attendance->movements as $idx => $m) {
                $from = Carbon::parse($m->from_datetime)->format('h:i A');
                $to = $m->actual_return_datetime ? Carbon::parse($m->actual_return_datetime)->format('h:i A') : '-';
                $parts[] = ($idx + 1).'. '.ucfirst((string) $m->movement_type).' ('.$from.' - '.$to.'): '.Str::limit((string) $m->purpose, 50);
            }

            return implode('; ', $parts);
        }

        return ucfirst((string) ($attendance->movement_type ?? '')).' ('
            .($attendance->movement_from ?? '-').' - '.($attendance->movement_to ?? '-').') '
            .Str::limit((string) ($attendance->movement_purpose ?? ''), 60);
    }

    protected static function esc(string $value): string
    {
        return htmlspecialchars($value, ENT_QUOTES | ENT_XML1, 'UTF-8');
    }
}
