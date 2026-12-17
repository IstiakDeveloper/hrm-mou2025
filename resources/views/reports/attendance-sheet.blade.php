<!DOCTYPE html>
<html lang="en">
<head>
    <meta http-equiv="Content-Type" content="text/html; charset=utf-8"/>
    <title>Daily Attendance Sheet Report</title>
    <style>
        @page {
            size: A4 landscape;
            margin: 5mm 6mm;
        }
        * {
            box-sizing: border-box;
        }
        body {
            font-family: 'DejaVu Sans', Arial, sans-serif;
            font-size: 8.5pt;
            line-height: 1.3;
            color: #0f172a;
            margin: 0;
            padding: 0;
        }
        .no-print-bar {
            margin-bottom: 10px;
            padding: 8px 12px;
            background: #f8fafc;
            border: 1px solid #cbd5e1;
            border-radius: 4px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
        }
        .no-print-bar button {
            padding: 6px 14px;
            font-size: 9pt;
            font-weight: 600;
            color: #fff;
            background: #0f172a;
            border: none;
            border-radius: 4px;
            cursor: pointer;
        }
        @media print {
            .no-print {
                display: none !important;
            }
        }
        .report-header {
            text-align: center;
            margin-bottom: 10px;
            padding-bottom: 6px;
            border-bottom: 1.5px solid #0f172a;
        }
        .header-table {
            width: 100%;
            border-collapse: collapse;
            border: none;
            margin: 0;
        }
        .header-table td {
            border: none;
            padding: 0;
            vertical-align: middle;
        }
        .company-name {
            font-size: 14pt;
            font-weight: bold;
            text-transform: uppercase;
            letter-spacing: 0.4px;
            color: #000;
        }
        .company-address {
            font-size: 8.5pt;
            color: #334155;
            margin-top: 1px;
        }
        .report-title {
            font-size: 10.5pt;
            font-weight: bold;
            margin-top: 3px;
            color: #0f172a;
        }
        .report-meta {
            font-size: 8pt;
            color: #475569;
            margin-top: 2px;
        }
        .summary-strip {
            width: 100%;
            border-collapse: collapse;
            margin-bottom: 10px;
            font-size: 8pt;
        }
        .summary-strip td {
            border: 1px solid #cbd5e1;
            background: #f8fafc;
            padding: 4px 6px;
            text-align: center;
        }
        .summary-label {
            font-size: 7pt;
            color: #475569;
            text-transform: uppercase;
            display: block;
        }
        .summary-val {
            font-size: 9.5pt;
            font-weight: bold;
            color: #0f172a;
        }
        .date-section {
            margin-bottom: 10px;
        }
        .date-header {
            background-color: #f1f5f9;
            border: 1px solid #94a3b8;
            padding: 5px 8px;
            margin-bottom: 0;
            font-weight: bold;
            font-size: 8.5pt;
        }
        .date-header-table {
            width: 100%;
            border-collapse: collapse;
            border: none;
            margin: 0;
        }
        .date-header-table td {
            border: none;
            padding: 0;
            vertical-align: middle;
        }
        .weekend-header {
            background-color: #fef3c7;
            border-color: #d97706;
            color: #78350f;
        }
        .holiday-header {
            background-color: #dbeafe;
            border-color: #2563eb;
            color: #1e3a8a;
        }
        .date-stats {
            font-size: 7.5pt;
            font-weight: normal;
            color: #334155;
            text-align: right;
        }
        table.data-table {
            width: 100%;
            border-collapse: collapse;
            margin-bottom: 8px;
            font-size: 7.5pt;
        }
        table.data-table thead {
            display: table-header-group;
        }
        table.data-table tr {
            page-break-inside: avoid;
        }
        table.data-table th,
        table.data-table td {
            border: 1px solid #94a3b8;
            padding: 3px 4px;
            vertical-align: top;
        }
        table.data-table th {
            background-color: #e2e8f0;
            font-weight: bold;
            text-align: center;
            color: #0f172a;
            font-size: 7.5pt;
        }
        .text-left { text-align: left; }
        .text-center { text-align: center; }
        .employee-name {
            font-weight: bold;
            font-size: 8pt;
            color: #0f172a;
        }
        .employee-details {
            font-size: 7pt;
            color: #475569;
            margin-top: 1px;
        }
        .movement-box {
            background-color: #f8fafc;
            border: 1px solid #cbd5e1;
            padding: 2px 4px;
            font-size: 7pt;
            text-align: left;
            margin-bottom: 2px;
        }
        .status-present { color: #047857; font-weight: bold; }
        .status-absent { color: #b91c1c; font-weight: bold; }
        .status-late { color: #c2410c; font-weight: bold; }
        .status-half_day { color: #a16207; font-weight: bold; }
        .status-leave { color: #1d4ed8; font-weight: bold; }
        .status-on_duty { color: #0f766e; font-weight: bold; }
        .no-records {
            text-align: center;
            color: #475569;
            padding: 8px;
            border: 1px solid #cbd5e1;
            border-top: none;
            font-style: italic;
            font-size: 8pt;
            background-color: #fff;
        }
        .badge {
            display: inline-block;
            padding: 1px 5px;
            border-radius: 2px;
            font-size: 7pt;
            font-weight: bold;
            margin-left: 4px;
            border: 1px solid currentColor;
        }
        .signatures-table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 38px;
            page-break-inside: avoid;
        }
        .signatures-table td {
            border: none;
            text-align: center;
            vertical-align: bottom;
            padding: 0 18px;
        }
        .sig-line {
            border-top: 1px solid #0f172a;
            padding-top: 4px;
            font-size: 8pt;
            font-weight: bold;
            color: #0f172a;
        }
        .sig-dept {
            font-size: 7.5pt;
            color: #475569;
        }
    </style>
</head>
@php
    $logoPath = public_path('logo.png');
    $logoSrc = file_exists($logoPath)
        ? 'data:image/png;base64,'.base64_encode(file_get_contents($logoPath))
        : null;
    $companyName = $companyName ?? config('payroll_reports.company_name', 'MOUSUMI');
    $overall = $summary['overall_stats'] ?? [];
@endphp
<body>
    @if (!empty($printMode))
        <div class="no-print no-print-bar">
            <span style="font-size: 8.5pt; color: #334155;">Use your browser print dialog (A4 Landscape recommended). For PDF or Excel download, use the buttons on the report page.</span>
            <button type="button" onclick="window.print()">Print Report</button>
        </div>
    @endif

    <div class="report-header">
        <table class="header-table">
            <tr>
                <td style="width: 75px; text-align: left;">
                    @if($logoSrc)
                        <img src="{{ $logoSrc }}" alt="Logo" style="height: 40px; width: auto; max-width: 60px;" />
                    @endif
                </td>
                <td style="text-align: center;">
                    <div class="company-name">{{ $companyName }}</div>
                    @if(!empty($companyAddress))
                        <div class="company-address">{{ $companyAddress }}</div>
                    @endif
                    <div class="report-title">Daily Attendance Sheet Report with Movement Details</div>
                    <div class="report-meta">
                        Period: {{ \Carbon\Carbon::parse($startDate)->format('d M, Y') }} to {{ \Carbon\Carbon::parse($endDate)->format('d M, Y') }}
                        @if(!empty($branchName)) | Branch: {{ $branchName }} @endif
                        @if(!empty($departmentName))
                            | Department: {{ $departmentName }}
                        @elseif(!empty($excludedDepartments))
                            | Excluded Departments: {{ implode(', ', $excludedDepartments) }}
                        @endif
                    </div>
                </td>
                <td style="width: 150px; text-align: right; font-size: 7pt; color: #475569;">
                    <div>Generated: {{ ($generatedAt ?? now())->format('d M Y, h:i A') }}</div>
                    <div>By: {{ $generatedBy ?? 'System' }}</div>
                </td>
            </tr>
        </table>
    </div>

    <table class="summary-strip">
        <tr>
            <td><span class="summary-label">Total Days</span><span class="summary-val">{{ $summary['total_days'] ?? 0 }}</span></td>
            <td><span class="summary-label">Working Days</span><span class="summary-val">{{ $summary['total_working_days'] ?? 0 }}</span></td>
            <td><span class="summary-label">Records</span><span class="summary-val">{{ $summary['total_attendance_records'] ?? 0 }}</span></td>
            <td><span class="summary-label">Present</span><span class="summary-val">{{ $overall['present'] ?? 0 }}</span></td>
            <td><span class="summary-label">Late</span><span class="summary-val">{{ $overall['late'] ?? 0 }}</span></td>
            <td><span class="summary-label">Absent</span><span class="summary-val">{{ $overall['absent'] ?? 0 }}</span></td>
            <td><span class="summary-label">Leave</span><span class="summary-val">{{ $overall['leave'] ?? 0 }}</span></td>
            <td><span class="summary-label">Movements</span><span class="summary-val">{{ $summary['total_movements'] ?? 0 }}</span></td>
        </tr>
    </table>

    @foreach($dateRange as $date)
        @php
            $dateObj = \Carbon\Carbon::parse($date);
            $dateStr = $dateObj->format('l, d F Y');
            $dateData = $attendanceByDate[$date] ?? null;
            $isWeekend = $dateData ? $dateData['is_weekend'] : false;
            $isHoliday = $dateData ? $dateData['is_holiday'] : false;
            $holiday = $dateData ? $dateData['holiday'] : null;
            $attendances = $dateData ? $dateData['attendances'] : collect();

            $headerClass = '';
            if ($isHoliday) {
                $headerClass = 'holiday-header';
            } elseif ($isWeekend) {
                $headerClass = 'weekend-header';
            }
        @endphp

        <div class="date-section">
            <div class="date-header {{ $headerClass }}">
                <table class="date-header-table">
                    <tr>
                        <td style="text-align: left;">
                            {{ $dateStr }}
                            @if($isHoliday)
                                <span class="badge">Holiday: {{ $holiday?->title }}</span>
                            @elseif($isWeekend)
                                <span class="badge">Weekend</span>
                            @endif
                        </td>
                        @if($dateData)
                            <td class="date-stats">
                                Present: {{ $dateData['total_present'] }} |
                                Absent: {{ $dateData['total_absent'] }} |
                                Late: {{ $dateData['total_late'] }} |
                                Movements: {{ $dateData['total_movements'] }}
                            </td>
                        @endif
                    </tr>
                </table>
            </div>

            @if($attendances->count() > 0)
                <table class="data-table">
                    <thead>
                        <tr>
                            <th style="width: 4%;">SL</th>
                            <th style="width: 22%;">Employee</th>
                            <th style="width: 9%;">Check In</th>
                            <th style="width: 9%;">Check Out</th>
                            <th style="width: 8%;">Status</th>
                            <th style="width: 10%;">Device</th>
                            <th style="width: 20%;">Movement Details</th>
                            <th style="width: 18%;">Remarks</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach($attendances as $attendance)
                            <tr>
                                <td class="text-center">{{ $loop->iteration }}</td>
                                <td class="text-left">
                                    <div class="employee-name">{{ $attendance->employee->name_en ?? $attendance->employee->full_name_en }}</div>
                                    <div class="employee-details">
                                        ID: {{ $attendance->employee->employee_id }}
                                        | {{ $attendance->employee->designation->name ?? 'N/A' }}
                                        | {{ $attendance->employee->department->name ?? 'N/A' }}
                                    </div>
                                </td>
                                <td class="text-center">
                                    @if($attendance->check_in_formatted)
                                        <strong>{{ $attendance->check_in_formatted }}</strong>
                                    @else
                                        <span style="color: #94a3b8;">-</span>
                                    @endif
                                </td>
                                <td class="text-center">
                                    @if($attendance->check_out_formatted)
                                        <strong>{{ $attendance->check_out_formatted }}</strong>
                                    @else
                                        <span style="color: #94a3b8;">-</span>
                                    @endif
                                </td>
                                <td class="text-center status-{{ $attendance->status }}">
                                    {{ ucfirst(str_replace('_', ' ', $attendance->status)) }}
                                </td>
                                <td class="text-center">{{ $attendance->device->name ?? 'Manual' }}</td>
                                <td class="text-left">
                                    @if($attendance->has_movement)
                                        @if($attendance->multiple_movements)
                                            <div class="movement-box">
                                                <strong style="color: #b91c1c;">{{ count($attendance->movements) }} Movements</strong><br>
                                                @foreach($attendance->movements as $index => $movement)
                                                    <div style="margin-top: 2px;">
                                                        <strong>{{ $index + 1 }}. {{ ucfirst($movement->movement_type) }}</strong>
                                                        ({{ \Carbon\Carbon::parse($movement->from_datetime)->format('h:i A') }} - {{ $movement->actual_return_datetime ? \Carbon\Carbon::parse($movement->actual_return_datetime)->format('h:i A') : '-' }})
                                                        - {{ \Illuminate\Support\Str::limit($movement->purpose, 40) }}
                                                    </div>
                                                @endforeach
                                            </div>
                                        @else
                                            <div class="movement-box">
                                                <strong>{{ ucfirst($attendance->movement_type) }}</strong>
                                                ({{ $attendance->movement_from }} - {{ $attendance->movement_to }})<br>
                                                <span>{{ \Illuminate\Support\Str::limit($attendance->movement_purpose, 50) }}</span>
                                                @if($attendance->movement_destination)
                                                    <br><span style="color: #475569;">Dest: {{ \Illuminate\Support\Str::limit($attendance->movement_destination, 30) }}</span>
                                                @endif
                                            </div>
                                        @endif
                                    @else
                                        <span style="color: #94a3b8;">No Movement</span>
                                    @endif
                                </td>
                                <td class="text-left">
                                    @if($attendance->auto_remarks)
                                        <strong>Auto:</strong> {{ $attendance->auto_remarks }}
                                    @endif
                                    @if($attendance->remarks)
                                        @if($attendance->auto_remarks)<br>@endif
                                        <strong>Manual:</strong> {{ $attendance->remarks }}
                                    @endif
                                    @if(!$attendance->auto_remarks && !$attendance->remarks)
                                        <span style="color: #94a3b8;">-</span>
                                    @endif
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            @else
                <div class="no-records">
                    @if($isHoliday)
                        Holiday: {{ $holiday?->title }} {{ $holiday?->description ? '- '.$holiday->description : '' }}
                    @elseif($isWeekend)
                        Weekend Day - No attendance records
                    @else
                        No attendance records found for this date
                    @endif
                </div>
            @endif
        </div>
    @endforeach

    @if(!empty($signatureBlocks))
        <table class="signatures-table">
            <tr>
                @foreach($signatureBlocks as $sig)
                    <td>
                        <div class="sig-line">{{ $sig['label'] ?? '' }}</div>
                        <div class="sig-dept">{{ $sig['department'] ?? '' }}</div>
                    </td>
                @endforeach
            </tr>
        </table>
    @endif

    @if (!empty($printMode))
        <script>
            window.addEventListener('load', () => window.print());
        </script>
    @endif
</body>
</html>
