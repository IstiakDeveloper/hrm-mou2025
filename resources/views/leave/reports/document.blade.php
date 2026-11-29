<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>{{ $title }}</title>
    <style>
        @if (empty($pdfMode))
            @page { size: A4 landscape; margin: 8mm 7mm; }
        @endif
        body { color: #000; font-family: DejaVu Sans, Arial, sans-serif; font-size: 9pt; margin: 0; }
        .payroll-report-header { text-align: center; border-bottom: 1px solid #000; padding: 0 0 4px; }
        .payroll-report-logo { height: 38px; width: auto; }
        .payroll-company-name { font-size: 15pt; font-weight: bold; }
        .payroll-company-address { font-size: 9pt; }
        .payroll-report-title { font-size: 11pt; font-weight: bold; }
        .meta { text-align: center; margin: 4px 0; }
        .note { font-size: 8pt; }
        h2 { font-size: 10pt; margin: 10px 0 4px; }
        table { width: 100%; border-collapse: collapse; margin-top: 6px; }
        th, td { padding: 3px 4px; border: 1px solid #000; vertical-align: top; }
        thead { display: table-header-group; }
        tr { page-break-inside: avoid; }
        th, .subtotal td, .branch td { font-weight: bold; background: #f2f2f2; }
        .branch { page-break-after: avoid; }
        .number { text-align: right; }
        .no-print { margin-bottom: 8px; }
        @media print { .no-print { display: none; } }
    </style>
</head>
<body>
    @if (!empty($printMode))
        <button type="button" class="no-print" onclick="window.print()">Print</button>
    @endif

    @include('payroll.reports.partials.header')
    <p class="meta"><strong>{{ $period }}</strong> | Balance Year {{ $balanceYear }}</p>
    <p class="meta">
        @foreach ($filterLabels as $label => $value)
            @unless ($loop->first) | @endunless
            {{ $label }}: {{ $value }}
        @endforeach
    </p>
    <p class="meta note">Available days reflect the stored leave balance for the listed year. Branch, project and department reflect current posting.</p>

    @if ($ledger)
        @php $employee = $ledger['employee']; @endphp
        <h2>{{ $employee['name'] }}{{ $employee['employee_code'] ? ' · '.$employee['employee_code'] : '' }}</h2>
        <p>{{ implode(' | ', array_filter([$employee['designation'], $employee['branch'], $employee['project'], $employee['department']])) }}</p>

        @if ($ledger['balances'])
            <table>
                <thead>
                    <tr><th>Year</th><th>Leave Type</th><th>Pay Status</th><th>Allocated Days</th><th>Used in Selected Period</th><th>Available Paid Days</th></tr>
                </thead>
                <tbody>
                    @foreach ($ledger['balances'] as $balance)
                        @php $missing = $balance['paid'] ? 'Not allocated' : '—'; @endphp
                        <tr>
                            <td>{{ $balance['year'] }}</td>
                            <td>{{ $balance['type'] }}</td>
                            <td>{{ $balance['paid'] ? 'Paid' : 'Unpaid' }}</td>
                            <td class="number">{{ $balance['allocated'] ?? $missing }}</td>
                            <td class="number">{{ $balance['used'] }}</td>
                            <td class="number">{{ $balance['available'] ?? $missing }}</td>
                        </tr>
                    @endforeach
                </tbody>
            </table>
        @endif

        <h2>Approved Leave Dates</h2>
        <table>
            <thead>
                <tr><th>Leave Date</th><th>Leave Type</th><th>Pay Status</th><th>Days</th><th>Application Ref</th></tr>
            </thead>
            <tbody>
                @forelse ($ledger['dates'] as $date)
                    <tr>
                        <td>{{ $date['date'] }}</td>
                        <td>{{ $date['type'] }}</td>
                        <td>{{ $date['paid'] ? 'Paid' : 'Unpaid' }}</td>
                        <td class="number">{{ $date['days'] }}</td>
                        <td>#{{ $date['application_id'] }}</td>
                    </tr>
                @empty
                    <tr><td colspan="5">No approved leave dates in this period.</td></tr>
                @endforelse
                <tr class="subtotal"><td colspan="3">Total Approved Days</td><td class="number">{{ $ledger['totals']['approved'] }}</td><td></td></tr>
            </tbody>
        </table>
    @elseif ($summary['rows'])
        <table>
            <thead>
                @if (empty($pdfMode))
                    <tr>
                        <th colspan="7">Employee Details</th>
                        <th colspan="3">Selected Period</th>
                        <th>Balance Year {{ $balanceYear }}</th>
                    </tr>
                @endif
                <tr>
                    <th>SL</th><th>Employee ID</th><th>Employee Name</th><th>Designation</th><th>Branch</th><th>Project</th><th>Department</th>
                    <th>Paid Days</th><th>Unpaid Days</th><th>Total Approved Days</th><th>Available Paid Days{{ !empty($pdfMode) ? ' ('.$balanceYear.')' : '' }}</th>
                </tr>
            </thead>
            <tbody>
                @php $branch = null; @endphp
                @foreach ($summary['rows'] as $row)
                    @if ($branch !== $row['branch_key'])
                        @php $branch = $row['branch_key']; @endphp
                        <tr class="branch"><td colspan="11">{{ $row['branch'] }}</td></tr>
                    @endif
                    <tr>
                        <td class="number">{{ $row['number'] }}</td>
                        <td>{{ $row['employee_code'] ?? '—' }}</td>
                        <td>{{ $row['name'] }}</td>
                        <td>{{ $row['designation'] ?? '—' }}</td>
                        <td>{{ $row['branch'] }}</td>
                        <td>{{ $row['project'] ?? '—' }}</td>
                        <td>{{ $row['department'] ?? '—' }}</td>
                        @include('leave.reports.total-cells', ['values' => $row])
                    </tr>
                    @if ($summary['branches'][$branch]['last_number'] === $row['number'])
                        <tr class="subtotal">
                            <td colspan="7">Branch Subtotal</td>
                            @include('leave.reports.total-cells', ['values' => $summary['branches'][$branch]['totals']])
                        </tr>
                    @endif
                @endforeach
                <tr class="subtotal">
                    <td colspan="7">Grand Total</td>
                    @include('leave.reports.total-cells', ['values' => $summary['totals']])
                </tr>
            </tbody>
        </table>
    @else
        <p>No employees match the selected filters.</p>
    @endif

    @if (!empty($printMode))
        <script>window.addEventListener('load', () => window.print());</script>
    @endif
</body>
</html>
