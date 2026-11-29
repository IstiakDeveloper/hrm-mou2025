import { PayrollReportDocumentHeader } from '@/components/payroll/PayrollReportDocumentHeader';
import { Button } from '@/components/ui/button';
import { APP_TIMEZONE, toFormDisplayDate } from '@/lib/display-date';
import { employeeDisplayName, type EmployeeNameFields } from '@/lib/employee-name';
import { formatSmartNumber } from '@/lib/format-smart-number';
import { handlePrintClose } from '@/lib/print-page';
import { Head } from '@inertiajs/react';
import { format, isValid } from 'date-fns';
import { ArrowLeft, Printer } from 'lucide-react';

type Entry = {
    id: number;
    date: string;
    start_time: string | null;
    return_time: string | null;
    start_place: string | null;
    destination: string | null;
    purpose: string | null;
    work_result: string | null;
    start_meter_reading: string | number | null;
    end_meter_reading: string | number | null;
    distance_km: string | number;
    personal_km: string | number | null;
    official_km: string | number;
};

type Props = {
    payment: {
        id: number;
        period_year: number;
        period_month: number;
        voucher_no: string | null;
        status: 'pending' | 'recommended' | 'approved';
        employee: (EmployeeNameFields & {
            pin?: string | null;
            employee_id?: string | null;
            branch?: { name: string } | null;
            department?: { name: string } | null;
            designation?: { name: string } | null;
        }) | null;
        log_books: Entry[];
    };
    companyName?: string;
    companyAddress?: string;
};

const statusLabels = { pending: 'Pending', recommended: 'Recommended', approved: 'Approved' };
const timeFormatter = new Intl.DateTimeFormat('en-GB', {
    timeZone: APP_TIMEZONE,
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
});

function entryTime(value: string | null, entryDate: string): string {
    if (!value) return '—';
    const time = new Date(value);
    if (!isValid(time)) return '—';
    const date = toFormDisplayDate(value);
    const clock = timeFormatter.format(time);

    return date && date !== entryDate ? `${date} ${clock}` : clock;
}

export default function LogBookPaymentRegister({ payment, companyName, companyAddress }: Props) {
    const { employee, log_books: entries } = payment;
    const period = format(new Date(payment.period_year, payment.period_month - 1, 1), 'MMMM yyyy');
    const totals = entries.reduce(
        (sum, entry) => ({
            total: sum.total + Number(entry.distance_km || 0),
            personal: sum.personal + Number(entry.personal_km || 0),
            official: sum.official + Number(entry.official_km || 0),
        }),
        { total: 0, personal: 0, official: 0 },
    );
    const metadata = [
        ['Employee', employee ? employeeDisplayName(employee) : '—'],
        ['PIN / ID', employee?.pin || employee?.employee_id || '—'],
        ['Designation', employee?.designation?.name || '—'],
        ['Branch / Department', [employee?.branch?.name, employee?.department?.name].filter(Boolean).join(' / ') || '—'],
        ['Settlement period', period],
        ['Voucher reference', payment.voucher_no || `Pending issuance (Payment #${payment.id})`],
        ['Payment status', statusLabels[payment.status]],
        ['Register entries', entries.length],
    ];

    return (
        <>
            <Head title={`Log Book Register - ${period}`} />
            <style>{`
                @page { size: A4 landscape; margin: 8mm; }
                .register-scroll { overflow-x: auto; padding: 0 12px 16px; }
                .register-sheet {
                    box-sizing: content-box;
                    width: 281mm;
                    padding: 8mm;
                    margin: 0 auto;
                    background: #fff;
                    color: #111827;
                    font-size: 8.5pt;
                    line-height: 1.3;
                }
                .register-meta {
                    display: grid;
                    grid-template-columns: 1.1fr 0.85fr 1fr 1.3fr;
                    gap: 1.5mm 3mm;
                    margin: 0 0 3mm;
                    padding: 2mm;
                    border: 1px solid #9ca3af;
                    overflow-wrap: anywhere;
                }
                .register-meta dt { font-size: 7.5pt; font-weight: 600; color: #374151; }
                .register-meta dd { margin: 0; }
                .register-table { table-layout: fixed; border-collapse: collapse; width: 100%; }
                .register-table th, .register-table td {
                    border: 1px solid #9ca3af;
                    padding: 1mm;
                    vertical-align: top;
                    overflow-wrap: anywhere;
                }
                .register-table th { background: #edf1f5; text-align: left; font-size: 8pt; font-weight: 700; }
                .register-table th.register-number, .register-number { text-align: right; font-variant-numeric: tabular-nums; }
                .register-text { white-space: pre-wrap; }
                .register-pair span { display: block; }
                .register-pair small { color: #4b5563; font-size: 7pt; }
                .register-total { background: #edf1f5; font-weight: 700; }
                @media print {
                    html, body { margin: 0 !important; padding: 0 !important; height: auto !important; overflow: visible !important; background: #fff !important; }
                    .register-toolbar { display: none !important; }
                    .register-scroll { overflow: visible; padding: 0; }
                    .register-sheet { width: auto; margin: 0; padding: 0; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
                    .register-meta { break-inside: avoid; }
                    .register-table thead { display: table-header-group; }
                    .register-table tr { break-inside: avoid; }
                }
            `}</style>

            <div className="register-toolbar mx-auto flex max-w-6xl flex-wrap gap-2 px-4 py-4">
                <Button
                    type="button"
                    variant="outline"
                    size="sm"
                    onClick={() => handlePrintClose(route('movement-log-book-payments.show', payment.id))}
                >
                    <ArrowLeft className="mr-1 h-4 w-4" />
                    Back to Payment
                </Button>
                <Button type="button" size="sm" disabled={entries.length === 0} onClick={() => window.print()}>
                    <Printer className="mr-1 h-4 w-4" />
                    Print / Save PDF
                </Button>
            </div>

            <div className="register-scroll">
                <main className="register-sheet">
                    <PayrollReportDocumentHeader companyName={companyName} companyAddress={companyAddress} title="Movement Log Book Register" />

                    <dl className="register-meta">
                        {metadata.map(([label, value]) => (
                            <div key={label}>
                                <dt>{label}</dt>
                                <dd>{value}</dd>
                            </div>
                        ))}
                    </dl>

                    <table className="register-table">
                        <colgroup>
                            {[3, 7, 9, 10.5, 10.5, 17, 17, 9.5, 5.5, 5.5, 5.5].map((width, index) => (
                                <col key={index} style={{ width: `${width}%` }} />
                            ))}
                        </colgroup>
                        <thead>
                            <tr>
                                <th scope="col">No.</th>
                                <th scope="col">Date</th>
                                <th scope="col">Out / Return</th>
                                <th scope="col">Start Place</th>
                                <th scope="col">Destination</th>
                                <th scope="col">Purpose</th>
                                <th scope="col">Work Result</th>
                                <th scope="col" className="register-number">Meter Reading</th>
                                <th scope="col" className="register-number">Total KM</th>
                                <th scope="col" className="register-number">Personal KM</th>
                                <th scope="col" className="register-number">Official KM</th>
                            </tr>
                        </thead>
                        <tbody>
                            {entries.map((entry, index) => {
                                const date = toFormDisplayDate(entry.date);

                                return (
                                    <tr key={entry.id}>
                                        <td>{index + 1}</td>
                                        <td>{date || '—'}</td>
                                        <td className="register-pair">
                                            <span><small>Out</small> {entryTime(entry.start_time, date)}</span>
                                            <span><small>In</small> {entryTime(entry.return_time, date)}</span>
                                        </td>
                                        <td className="register-text">{entry.start_place || '—'}</td>
                                        <td className="register-text">{entry.destination || '—'}</td>
                                        <td className="register-text">{entry.purpose || '—'}</td>
                                        <td className="register-text">{entry.work_result || '—'}</td>
                                        <td className="register-number register-pair">
                                            <span><small>Start</small> {formatSmartNumber(entry.start_meter_reading)}</span>
                                            <span><small>End</small> {formatSmartNumber(entry.end_meter_reading)}</span>
                                        </td>
                                        <td className="register-number">{formatSmartNumber(entry.distance_km)}</td>
                                        <td className="register-number">{formatSmartNumber(entry.personal_km)}</td>
                                        <td className="register-number">{formatSmartNumber(entry.official_km)}</td>
                                    </tr>
                                );
                            })}
                            {entries.length > 0 ? (
                                <tr className="register-total">
                                    <td colSpan={8} className="register-number">Register Total (KM)</td>
                                    <td className="register-number">{formatSmartNumber(totals.total)}</td>
                                    <td className="register-number">{formatSmartNumber(totals.personal)}</td>
                                    <td className="register-number">{formatSmartNumber(totals.official)}</td>
                                </tr>
                            ) : (
                                <tr><td colSpan={11}>No register entries are linked to this payment.</td></tr>
                            )}
                        </tbody>
                    </table>
                </main>
            </div>
        </>
    );
}
