import React, { useState, useMemo } from 'react';
import { Head, Link, router, useForm } from '@inertiajs/react';
import Layout from '@/layouts/AdminLayout';
import { PageSurface } from '@/components/page-surface';
import {
    Table,
    TableBody,
    TableCell,
    TableHead,
    TableHeader,
    TableRow,
} from '@/components/ui/table';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
    Select,
    SelectContent,
    SelectItem,
    SelectTrigger,
    SelectValue,
} from '@/components/ui/select';
import {
    Dialog,
    DialogContent,
    DialogDescription,
    DialogFooter,
    DialogHeader,
    DialogTitle,
} from '@/components/ui/dialog';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import {
    Check,
    X,
    Search,
    ShieldCheck,
    Clock,
    AlertTriangle,
    Filter,
    Lock,
    CheckCircle2,
    DollarSign,
    ChevronLeft,
    ChevronRight,
    Printer,
    RefreshCw,
    ShieldOff,
    SlidersHorizontal,
    RotateCcw,
    CheckSquare,
    Square,
    Layers,
} from 'lucide-react';

interface PenaltyRecord {
    id: number;
    penalty_type?: 'movement_overdue' | 'attendance_absent' | string;
    absent_date?: string | null;
    resolution_status?: string | null;
    resolution_type?: string | null;
    overdue_days: number;
    fine_per_day: number;
    total_fine: number;
    payment_method: string | null;
    sender_number: string | null;
    transaction_id: string | null;
    status: 'unpaid' | 'pending_verification' | 'approved' | 'rejected';
    admin_remarks: string | null;
    created_at: string;
    employee?: {
        name_en?: string;
        name_bn?: string;
        first_name?: string;
        last_name?: string;
        employee_id: string;
        branch?: {
            name: string;
        };
    };
    movement?: {
        id: number;
        purpose: string;
        from_datetime: string;
        actual_return_datetime?: string | null;
    };
    approver?: {
        name: string;
    };
}

interface PaginatedPenalties {
    data: PenaltyRecord[];
    meta: {
        current_page: number;
        from: number | null;
        last_page: number;
        links: Array<{ url: string | null; label: string; active: boolean }>;
        path: string;
        per_page: number;
        to: number | null;
        total: number;
    };
    links: {
        first: string | null;
        last: string | null;
        prev: string | null;
        next: string | null;
    };
}

interface Props {
    pendingPenalties: PaginatedPenalties;
    paidPenalties: PaginatedPenalties;
    allPaidPenalties?: PenaltyRecord[];
    waivedPenalties?: PaginatedPenalties;
    rejectedPenalties?: PaginatedPenalties;
    unpaidPenalties?: PaginatedPenalties;
    allPenalties: PaginatedPenalties;
    branches: Array<{ id: number; name: string }>;
    stats: {
        unpaid_count: number;
        pending_count: number;
        approved_count: number;
        paid_count?: number;
        waived_count?: number;
        rejected_count: number;
        total_count: number;
        total_fine_amount: number;
        movement_overdue_count?: number;
        attendance_absent_count?: number;
    };
    paidStats?: {
        count: number;
        total_amount: number;
        total_overdue_days: number;
    };
    waivedStats?: {
        count: number;
        total_amount: number;
        total_overdue_days: number;
    };
    tab: string;
    filters: {
        status?: string;
        penalty_type?: string;
        search?: string;
        branch_id?: string;
        start_date?: string;
        end_date?: string;
        tab?: string;
        per_page?: number;
    };
}

export default function PenaltyAdmin({
    pendingPenalties,
    paidPenalties,
    allPaidPenalties,
    waivedPenalties,
    rejectedPenalties,
    unpaidPenalties,
    allPenalties,
    branches,
    stats,
    paidStats,
    waivedStats,
    filters,
}: Props) {
    const [activeTab, setActiveTab] = useState<string>(filters.tab || (stats.pending_count > 0 ? 'pending' : 'all'));
    const [search, setSearch] = useState(filters.search || '');
    const [statusFilter, setStatusFilter] = useState(filters.status || 'all');
    const [penaltyTypeFilter, setPenaltyTypeFilter] = useState(filters.penalty_type || 'all');
    const [branchFilter, setBranchFilter] = useState(filters.branch_id || 'all');
    const [startDate, setStartDate] = useState(filters.start_date || '');
    const [endDate, setEndDate] = useState(filters.end_date || '');
    const [perPage, setPerPage] = useState(String(filters.per_page || 15));
    const [showMobileFilters, setShowMobileFilters] = useState(false);

    const [selectedIds, setSelectedIds] = useState<number[]>([]);
    const [payingPenalty, setPayingPenalty] = useState<PenaltyRecord | null>(null);
    const [waivingPenalty, setWaivingPenalty] = useState<PenaltyRecord | null>(null);
    const [rejectingPenalty, setRejectingPenalty] = useState<PenaltyRecord | null>(null);

    const [isBulkPayOpen, setIsBulkPayOpen] = useState(false);
    const [isBulkWaiveOpen, setIsBulkWaiveOpen] = useState(false);
    const [isBulkRejectOpen, setIsBulkRejectOpen] = useState(false);
    const [isSyncing, setIsSyncing] = useState(false);

    const printablePaidList = allPaidPenalties && allPaidPenalties.length > 0 ? allPaidPenalties : (paidPenalties?.data || []);

    const currentTabRecords = useMemo(() => {
        switch (activeTab) {
            case 'pending':
                return pendingPenalties?.data || [];
            case 'unpaid':
                return unpaidPenalties?.data || [];
            case 'rejected':
                return rejectedPenalties?.data || [];
            case 'all':
                return allPenalties?.data || [];
            default:
                return [];
        }
    }, [activeTab, pendingPenalties, unpaidPenalties, rejectedPenalties, allPenalties]);

    const currentActionableRecords = useMemo(
        () => currentTabRecords.filter((item) => item.status !== 'approved'),
        [currentTabRecords]
    );

    const selectedTotalFine = useMemo(() => {
        const allRecords = [
            ...(pendingPenalties?.data || []),
            ...(unpaidPenalties?.data || []),
            ...(rejectedPenalties?.data || []),
            ...(allPenalties?.data || []),
        ];
        const recordMap = new Map<number, PenaltyRecord>();
        allRecords.forEach((r) => recordMap.set(r.id, r));
        return selectedIds.reduce((sum, id) => {
            const item = recordMap.get(id);
            return sum + (item ? Number(item.total_fine || 0) : 0);
        }, 0);
    }, [selectedIds, pendingPenalties, unpaidPenalties, rejectedPenalties, allPenalties]);

    const handleToggleSelectAll = () => {
        if (currentActionableRecords.length === 0) return;
        const pageIds = currentActionableRecords.map((r) => r.id);
        const allSelected = pageIds.every((id) => selectedIds.includes(id));
        if (allSelected) {
            setSelectedIds((prev) => prev.filter((id) => !pageIds.includes(id)));
        } else {
            setSelectedIds((prev) => Array.from(new Set([...prev, ...pageIds])));
        }
    };

    const handleToggleItem = (id: number) => {
        setSelectedIds((prev) => (prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id]));
    };

    const handleClearSelection = () => setSelectedIds([]);

    const handleSyncPenalties = () => {
        setIsSyncing(true);
        router.post(route('movement-penalties.sync'), {}, { onFinish: () => setIsSyncing(false) });
    };

    const { data: payData, setData: setPayData, post: postPay, processing: payProcessing, reset: resetPay } = useForm({
        action_type: 'paid',
        payment_method: 'cash',
        sender_number: 'Cash Payment',
        transaction_id: '',
        admin_remarks: 'Payment verified and user account unlocked.',
    });

    const { data: waiveData, setData: setWaiveData, post: postWaive, processing: waiveProcessing, reset: resetWaive } = useForm({
        action_type: 'waive',
        admin_remarks: 'Waived by Admin without payment and account unlocked.',
    });

    const { data: rejectData, setData: setRejectData, post: postReject, processing: rejectProcessing, reset: resetReject } = useForm({
        admin_remarks: '',
    });

    const { data: bulkData, setData: setBulkData, post: postBulk, processing: bulkProcessing, reset: resetBulk } = useForm({
        ids: [] as number[],
        action: 'paid' as 'paid' | 'waive' | 'reject',
        payment_method: 'cash',
        sender_number: 'Cash Payment',
        admin_remarks: '',
    });

    const formatDateTime = (dtStr?: string | null) => {
        if (!dtStr) return 'N/A';
        try {
            const d = new Date(dtStr.includes('T') ? dtStr : dtStr.replace(' ', 'T'));
            if (isNaN(d.getTime())) return dtStr;
            return d.toLocaleString('en-GB', {
                day: '2-digit',
                month: 'short',
                hour: '2-digit',
                minute: '2-digit',
                hour12: true,
            });
        } catch {
            return dtStr;
        }
    };

    const getEmployeeName = (employee?: PenaltyRecord['employee']) => {
        if (!employee) return 'Unknown';
        if (employee.name_en) return employee.name_en;
        if (employee.name_bn) return employee.name_bn;
        if (employee.first_name || employee.last_name) return `${employee.first_name || ''} ${employee.last_name || ''}`.trim();
        return employee.employee_id || 'Unknown';
    };

    const handleFilter = (tabName = activeTab, perPageValue = perPage, nextType?: string) => {
        const targetTab = statusFilter !== 'all' && tabName !== 'all' ? 'all' : tabName;
        if (targetTab !== activeTab) {
            setActiveTab(targetTab);
        }
        const effectiveType = nextType ?? penaltyTypeFilter;
        router.get(
            route('movement-penalties.index'),
            {
                tab: targetTab,
                search: search || undefined,
                status: statusFilter === 'all' ? undefined : statusFilter,
                penalty_type: effectiveType === 'all' ? undefined : effectiveType,
                branch_id: branchFilter === 'all' ? undefined : branchFilter,
                start_date: startDate || undefined,
                end_date: endDate || undefined,
                per_page: perPageValue,
            },
            { preserveState: true, replace: true }
        );
    };

    const handleResetFilters = () => {
        setSearch('');
        setStatusFilter('all');
        setPenaltyTypeFilter('all');
        setBranchFilter('all');
        setStartDate('');
        setEndDate('');
        setSelectedIds([]);
        router.get(route('movement-penalties.index'), { tab: activeTab }, { preserveState: true, replace: true });
    };

    const handleTabChange = (newTab: string) => {
        setActiveTab(newTab);
        setSelectedIds([]);
        handleFilter(newTab);
    };

    const handlePerPageChange = (value: string) => {
        setPerPage(value);
        handleFilter(activeTab, value);
    };

    const openPayModal = (item: PenaltyRecord) => {
        setPayData({
            action_type: 'paid',
            payment_method: item.payment_method || 'cash',
            sender_number: item.sender_number || (item.payment_method === 'cash' || !item.payment_method ? 'Cash Payment' : ''),
            transaction_id: item.transaction_id || '',
            admin_remarks: 'Payment verified and account unlocked.',
        });
        setPayingPenalty(item);
    };

    const openWaiveModal = (item: PenaltyRecord) => {
        setWaiveData({
            action_type: 'waive',
            admin_remarks: 'Waived by Admin without payment and account unlocked.',
        });
        setWaivingPenalty(item);
    };

    const openRejectModal = (item: PenaltyRecord) => {
        setRejectData({ admin_remarks: '' });
        setRejectingPenalty(item);
    };

    const handlePaySubmit = (e: React.FormEvent) => {
        e.preventDefault();
        if (!payingPenalty) return;
        postPay(route('movement-penalties.approve', payingPenalty.id), {
            onSuccess: () => {
                setPayingPenalty(null);
                resetPay();
                setSelectedIds((prev) => prev.filter((id) => id !== payingPenalty.id));
            },
        });
    };

    const handleWaiveSubmit = (e: React.FormEvent) => {
        e.preventDefault();
        if (!waivingPenalty) return;
        postWaive(route('movement-penalties.approve', waivingPenalty.id), {
            onSuccess: () => {
                setWaivingPenalty(null);
                resetWaive();
                setSelectedIds((prev) => prev.filter((id) => id !== waivingPenalty.id));
            },
        });
    };

    const handleRejectSubmit = (e: React.FormEvent) => {
        e.preventDefault();
        if (!rejectingPenalty) return;
        postReject(route('movement-penalties.reject', rejectingPenalty.id), {
            onSuccess: () => {
                setRejectingPenalty(null);
                resetReject();
                setSelectedIds((prev) => prev.filter((id) => id !== rejectingPenalty.id));
            },
        });
    };

    const openBulkPayModal = () => {
        setBulkData({
            ids: selectedIds,
            action: 'paid',
            payment_method: 'cash',
            sender_number: 'Cash Payment',
            admin_remarks: 'Bulk penalty payment verified and accounts unlocked.',
        });
        setIsBulkPayOpen(true);
    };

    const openBulkWaiveModal = () => {
        setBulkData({
            ids: selectedIds,
            action: 'waive',
            payment_method: 'cash',
            sender_number: '',
            admin_remarks: 'Bulk waived by Admin without payment and accounts unlocked.',
        });
        setIsBulkWaiveOpen(true);
    };

    const openBulkRejectModal = () => {
        setBulkData({
            ids: selectedIds,
            action: 'reject',
            payment_method: 'cash',
            sender_number: '',
            admin_remarks: 'Bulk rejected by Admin.',
        });
        setIsBulkRejectOpen(true);
    };

    const handleBulkSubmit = (e: React.FormEvent) => {
        e.preventDefault();
        if (selectedIds.length === 0) return;
        postBulk(route('movement-penalties.bulk'), {
            onSuccess: () => {
                setIsBulkPayOpen(false);
                setIsBulkWaiveOpen(false);
                setIsBulkRejectOpen(false);
                resetBulk();
                setSelectedIds([]);
            },
        });
    };

    const isAbsentPenalty = (item: PenaltyRecord) => item.penalty_type === 'attendance_absent';

    const getStatusBadge = (status: PenaltyRecord['status']) => {
        switch (status) {
            case 'approved':
                return (
                    <Badge className="bg-emerald-50 text-emerald-700 border border-emerald-200 font-semibold text-[10px] px-1.5 py-0.5 rounded whitespace-nowrap">
                        <CheckCircle2 className="w-2.5 h-2.5 mr-1 text-emerald-600" />
                        Unlocked
                    </Badge>
                );
            case 'pending_verification':
                return (
                    <Badge className="bg-amber-50 text-amber-700 border border-amber-200 font-semibold text-[10px] px-1.5 py-0.5 rounded whitespace-nowrap">
                        <Clock className="w-2.5 h-2.5 mr-1 text-amber-600 animate-pulse" />
                        Pending
                    </Badge>
                );
            case 'rejected':
                return (
                    <Badge className="bg-rose-50 text-rose-700 border border-rose-200 font-semibold text-[10px] px-1.5 py-0.5 rounded whitespace-nowrap">
                        <X className="w-2.5 h-2.5 mr-1 text-rose-600" />
                        Rejected
                    </Badge>
                );
            default:
                return (
                    <Badge className="bg-slate-100 text-slate-700 border border-slate-200 font-semibold text-[10px] px-1.5 py-0.5 rounded whitespace-nowrap">
                        <Lock className="w-2.5 h-2.5 mr-1 text-slate-500" />
                        Locked
                    </Badge>
                );
        }
    };

    const renderResolutionBadge = (item: PenaltyRecord) => {
        if (!isAbsentPenalty(item) || item.status !== 'approved') return null;
        if (item.resolution_status === 'pending') {
            return (
                <Badge variant="outline" className="bg-amber-50 text-amber-700 border-amber-200 text-[9px] px-1.5 py-0 ml-1">
                    Resolution Pending
                </Badge>
            );
        }
        if (item.resolution_status === 'resolved' && item.resolution_type) {
            const labelMap: Record<string, string> = {
                present: 'Present',
                leave: 'Leave',
                movement: 'Movement',
                absent_confirmed: 'Absent',
            };
            return (
                <Badge variant="outline" className="bg-emerald-50 text-emerald-700 border-emerald-200 text-[9px] px-1.5 py-0 ml-1">
                    Resolved: {labelMap[item.resolution_type] || item.resolution_type}
                </Badge>
            );
        }
        return null;
    };

    const renderPenaltyTypeBadge = (item: PenaltyRecord) =>
        isAbsentPenalty(item) ? (
            <Badge variant="outline" className="bg-rose-50 text-rose-700 border-rose-200 text-[9px] font-semibold px-1.5 py-0">
                Absent (৳30)
            </Badge>
        ) : (
            <Badge variant="outline" className="bg-indigo-50 text-indigo-700 border-indigo-200 text-[9px] font-semibold px-1.5 py-0">
                Movement (৳20/d)
            </Badge>
        );

    const renderPagination = (paginated?: PaginatedPenalties) => {
        if (!paginated?.meta || paginated.meta.total <= 0) return null;

        return (
            <div className="flex flex-col sm:flex-row items-center justify-between gap-2 border-t border-zinc-200/70 bg-zinc-50/80 px-3 py-2 text-[11px]">
                <div className="flex flex-wrap items-center gap-2.5 text-zinc-500">
                    <div className="flex items-center gap-1.5">
                        <span>Rows:</span>
                        <Select value={perPage} onValueChange={handlePerPageChange}>
                            <SelectTrigger className="h-7 w-[60px] border-zinc-200 bg-white text-[11px]">
                                <SelectValue placeholder="15" />
                            </SelectTrigger>
                            <SelectContent className="bg-white">
                                <SelectItem value="10">10</SelectItem>
                                <SelectItem value="15">15</SelectItem>
                                <SelectItem value="25">25</SelectItem>
                                <SelectItem value="50">50</SelectItem>
                                <SelectItem value="100">100</SelectItem>
                            </SelectContent>
                        </Select>
                    </div>
                    <span>
                        Showing <span className="font-semibold text-zinc-800">{paginated.meta.from || 0}</span>-
                        <span className="font-semibold text-zinc-800">{paginated.meta.to || 0}</span> of{' '}
                        <span className="font-semibold text-zinc-800">{paginated.meta.total}</span>
                    </span>
                </div>

                {paginated.meta.last_page > 1 && (
                    <div className="flex items-center gap-1">
                        {paginated.links?.prev && (
                            <Link
                                href={paginated.links.prev}
                                preserveState
                                className="p-1 rounded-md border border-zinc-200 bg-white text-zinc-600 hover:bg-zinc-100"
                            >
                                <ChevronLeft className="w-3.5 h-3.5" />
                            </Link>
                        )}
                        {paginated.meta.links?.slice(1, -1).map((link, i) => (
                            <Link
                                key={i}
                                href={link.url || '#'}
                                preserveState
                                className={`px-2 py-0.5 rounded-md text-[11px] font-semibold ${
                                    link.active
                                        ? 'bg-emerald-600 text-white'
                                        : 'bg-white border border-zinc-200 text-zinc-700 hover:bg-zinc-100'
                                }`}
                                dangerouslySetInnerHTML={{ __html: link.label }}
                            />
                        ))}
                        {paginated.links?.next && (
                            <Link
                                href={paginated.links.next}
                                preserveState
                                className="p-1 rounded-md border border-zinc-200 bg-white text-zinc-600 hover:bg-zinc-100"
                            >
                                <ChevronRight className="w-3.5 h-3.5" />
                            </Link>
                        )}
                    </div>
                )}
            </div>
        );
    };

    const selectedBranchName = branches?.find((b) => String(b.id) === branchFilter)?.name || 'All Branches';
    const isAllCurrentActionableSelected =
        currentActionableRecords.length > 0 && currentActionableRecords.every((r) => selectedIds.includes(r.id));

    const renderTabTable = (
        paginated: PaginatedPenalties | undefined,
        options: { selectable?: boolean; emptyText: string; showReject?: boolean; summaryBar?: React.ReactNode }
    ) => {
        const rows = paginated?.data || [];
        const selectable = options.selectable ?? false;

        return (
            <Card className="border-zinc-200/80 bg-white shadow-sm overflow-hidden rounded-xl">
                {options.summaryBar}

                {/* Mobile Cards */}
                <div className="md:hidden divide-y divide-zinc-100">
                    {rows.length === 0 ? (
                        <div className="p-6 text-center text-xs text-zinc-400">{options.emptyText}</div>
                    ) : (
                        rows.map((item) => {
                            const isSelected = selectedIds.includes(item.id);
                            const canSelect = selectable && item.status !== 'approved';
                            return (
                                <div key={item.id} className={`p-3 space-y-2 ${isSelected ? 'bg-indigo-50/40' : ''}`}>
                                    <div className="flex items-start justify-between gap-2">
                                        <div className="flex items-start gap-2 min-w-0">
                                            {canSelect && (
                                                <button type="button" onClick={() => handleToggleItem(item.id)} className="mt-0.5 text-zinc-400">
                                                    {isSelected ? <CheckSquare className="w-4 h-4 text-indigo-600" /> : <Square className="w-4 h-4" />}
                                                </button>
                                            )}
                                            <div className="min-w-0">
                                                <p className="text-xs font-bold text-zinc-900 truncate">{getEmployeeName(item.employee)}</p>
                                                <p className="text-[10px] text-zinc-500">
                                                    {item.employee?.employee_id} · {item.employee?.branch?.name || 'Main Office'}
                                                </p>
                                            </div>
                                        </div>
                                        {getStatusBadge(item.status)}
                                    </div>
                                    <div className="flex flex-wrap items-center gap-1">
                                        {renderPenaltyTypeBadge(item)}
                                        {renderResolutionBadge(item)}
                                    </div>
                                    <div className="text-[11px] text-zinc-600">
                                        {isAbsentPenalty(item)
                                            ? `Absent Date: ${item.absent_date ? item.absent_date.slice(0, 10) : 'N/A'}`
                                            : `#${item.movement?.id} - ${item.movement?.purpose || 'N/A'}`}
                                    </div>
                                    <div className="flex items-center justify-between text-[11px] pt-1 border-t border-zinc-100">
                                        <span className="font-bold text-rose-600">৳{Number(item.total_fine).toFixed(2)}</span>
                                        <span className="text-zinc-500 font-mono">
                                            {item.sender_number || item.transaction_id || (item.status === 'approved' ? 'Waived/Cash' : 'Unpaid')}
                                        </span>
                                    </div>
                                    {item.status !== 'approved' && (
                                        <div className="flex items-center gap-1.5 pt-1">
                                            <Button size="sm" onClick={() => openPayModal(item)} className="h-7 flex-1 bg-emerald-600 hover:bg-emerald-700 text-white text-[11px]">
                                                <Check className="w-3 h-3 mr-1" /> Pay
                                            </Button>
                                            <Button size="sm" variant="outline" onClick={() => openWaiveModal(item)} className="h-7 flex-1 border-indigo-200 text-indigo-700 text-[11px]">
                                                <ShieldOff className="w-3 h-3 mr-1" /> Waive
                                            </Button>
                                            {options.showReject && item.status === 'pending_verification' && (
                                                <Button size="sm" variant="outline" onClick={() => openRejectModal(item)} className="h-7 border-rose-200 text-rose-700 text-[11px] px-2">
                                                    <X className="w-3 h-3" />
                                                </Button>
                                            )}
                                        </div>
                                    )}
                                </div>
                            );
                        })
                    )}
                </div>

                {/* Desktop Compact Table (Fits cleanly without horizontal overflow) */}
                <div className="hidden md:block">
                    <Table className="w-full table-fixed">
                        <TableHeader className="bg-zinc-50/90 border-b border-zinc-200">
                            <TableRow className="hover:bg-transparent">
                                {selectable && (
                                    <TableHead className="w-8 px-2 h-8 text-center">
                                        <button type="button" onClick={handleToggleSelectAll} className="text-zinc-500 hover:text-zinc-900">
                                            {isAllCurrentActionableSelected ? (
                                                <CheckSquare className="w-3.5 h-3.5 text-indigo-600" />
                                            ) : (
                                                <Square className="w-3.5 h-3.5" />
                                            )}
                                        </button>
                                    </TableHead>
                                )}
                                <TableHead className="w-[19%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600">Employee</TableHead>
                                <TableHead className="w-[26%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600">Type &amp; Details</TableHead>
                                <TableHead className="w-[10%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600">Fine</TableHead>
                                <TableHead className="w-[17%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600">Payment / Note</TableHead>
                                <TableHead className="w-[12%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600">Status</TableHead>
                                <TableHead className="w-[16%] px-2.5 h-8 text-[10px] font-bold uppercase tracking-wider text-zinc-600 text-right">Action</TableHead>
                            </TableRow>
                        </TableHeader>
                        <TableBody className="divide-y divide-zinc-100">
                            {rows.length === 0 ? (
                                <TableRow>
                                    <TableCell colSpan={selectable ? 7 : 6} className="py-10 text-center text-xs text-zinc-400">
                                        {options.emptyText}
                                    </TableCell>
                                </TableRow>
                            ) : (
                                rows.map((item) => {
                                    const isSelected = selectedIds.includes(item.id);
                                    const canSelect = selectable && item.status !== 'approved';
                                    return (
                                        <TableRow key={item.id} className={`hover:bg-zinc-50/80 ${isSelected ? 'bg-indigo-50/40' : ''}`}>
                                            {selectable && (
                                                <TableCell className="px-2 py-2 text-center align-top">
                                                    {canSelect && (
                                                        <button type="button" onClick={() => handleToggleItem(item.id)} className="text-zinc-400 hover:text-indigo-600 mt-0.5">
                                                            {isSelected ? <CheckSquare className="w-3.5 h-3.5 text-indigo-600" /> : <Square className="w-3.5 h-3.5" />}
                                                        </button>
                                                    )}
                                                </TableCell>
                                            )}
                                            <TableCell className="px-2.5 py-2 align-top">
                                                <div className="text-[11px] font-bold text-zinc-900 truncate" title={getEmployeeName(item.employee)}>
                                                    {getEmployeeName(item.employee)}
                                                </div>
                                                <div className="text-[10px] text-zinc-500 truncate" title={`${item.employee?.employee_id} · ${item.employee?.branch?.name || 'Main Office'}`}>
                                                    {item.employee?.employee_id} · {item.employee?.branch?.name || 'Main Office'}
                                                </div>
                                            </TableCell>
                                            <TableCell className="px-2.5 py-2 align-top">
                                                <div className="flex flex-wrap items-center gap-1 mb-0.5">
                                                    {renderPenaltyTypeBadge(item)}
                                                    {renderResolutionBadge(item)}
                                                </div>
                                                <div
                                                    className="text-[11px] text-zinc-700 font-medium truncate"
                                                    title={
                                                        isAbsentPenalty(item)
                                                            ? `Absent Date: ${item.absent_date ? item.absent_date.slice(0, 10) : 'N/A'}`
                                                            : `#${item.movement?.id} - ${item.movement?.purpose || 'N/A'}`
                                                    }
                                                >
                                                    {isAbsentPenalty(item)
                                                        ? `Date: ${item.absent_date ? item.absent_date.slice(0, 10) : 'N/A'}`
                                                        : `#${item.movement?.id} - ${item.movement?.purpose || 'N/A'}`}
                                                </div>
                                                {!isAbsentPenalty(item) && (
                                                    <div className="text-[10px] text-zinc-400 truncate">
                                                        {formatDateTime(item.movement?.from_datetime)}
                                                    </div>
                                                )}
                                            </TableCell>
                                            <TableCell className="px-2.5 py-2 align-top whitespace-nowrap">
                                                <div className="text-[11px] font-bold text-rose-600">৳{Number(item.total_fine).toFixed(0)}</div>
                                                <div className="text-[10px] text-zinc-500">{item.overdue_days}d</div>
                                            </TableCell>
                                            <TableCell className="px-2.5 py-2 align-top">
                                                {item.sender_number || item.transaction_id || item.payment_method ? (
                                                    <>
                                                        <div className="text-[10px] font-semibold text-zinc-800 uppercase truncate">
                                                            {item.payment_method || 'Paid'} {item.sender_number ? `· ${item.sender_number}` : ''}
                                                        </div>
                                                        {item.transaction_id && (
                                                            <div className="text-[10px] font-mono text-zinc-500 truncate" title={item.transaction_id}>
                                                                Trx: {item.transaction_id}
                                                            </div>
                                                        )}
                                                    </>
                                                ) : (
                                                    <span className="text-[10px] text-zinc-400">
                                                        {item.status === 'approved' ? 'Waived / Direct' : 'Not submitted'}
                                                    </span>
                                                )}
                                            </TableCell>
                                            <TableCell className="px-2.5 py-2 align-top">
                                                {getStatusBadge(item.status)}
                                            </TableCell>
                                            <TableCell className="px-2.5 py-2 align-top text-right whitespace-nowrap">
                                                {item.status !== 'approved' ? (
                                                    <div className="inline-flex items-center gap-1">
                                                        <Button
                                                            size="sm"
                                                            onClick={() => openPayModal(item)}
                                                            className="h-6 px-2 bg-emerald-600 hover:bg-emerald-700 text-white text-[10px] font-semibold rounded"
                                                        >
                                                            Pay
                                                        </Button>
                                                        <Button
                                                            size="sm"
                                                            variant="outline"
                                                            onClick={() => openWaiveModal(item)}
                                                            className="h-6 px-2 border-indigo-200 text-indigo-700 hover:bg-indigo-50 text-[10px] font-semibold rounded"
                                                        >
                                                            Waive
                                                        </Button>
                                                        {options.showReject && item.status === 'pending_verification' && (
                                                            <Button
                                                                size="sm"
                                                                variant="outline"
                                                                onClick={() => openRejectModal(item)}
                                                                className="h-6 px-1.5 border-rose-200 text-rose-700 hover:bg-rose-50 text-[10px] rounded"
                                                                title="Reject"
                                                            >
                                                                <X className="w-3 h-3" />
                                                            </Button>
                                                        )}
                                                    </div>
                                                ) : (
                                                    <span className="text-[10px] text-zinc-500 truncate block" title={item.admin_remarks || ''}>
                                                        {item.approver ? `By ${item.approver.name}` : 'Approved'}
                                                    </span>
                                                )}
                                            </TableCell>
                                        </TableRow>
                                    );
                                })
                            )}
                        </TableBody>
                    </Table>
                </div>

                {renderPagination(paginated)}
            </Card>
        );
    };

    return (
        <Layout>
            <Head title="Penalties Administration (Movement & Absent)" />

            <style>{`
                @page { size: A4 portrait; margin: 8mm; }
                @media print {
                    #printable-paid-report { display: block !important; width: 100% !important; margin: 0 !important; padding: 0 !important; background: #fff !important; color: #000 !important; font-size: 10px !important; }
                    #printable-paid-report table { width: 100% !important; table-layout: fixed !important; border-collapse: collapse !important; }
                    #printable-paid-report th, #printable-paid-report td { white-space: nowrap !important; overflow: hidden !important; text-overflow: ellipsis !important; padding: 4px 5px !important; line-height: 1.2 !important; }
                }
            `}</style>

            <PageSurface className="w-full max-w-none space-y-3 bg-zinc-50/60 p-2.5 sm:p-4 print:hidden">
                {/* 1. COMPACT HEADER */}
                <div className="bg-white border border-zinc-200/80 rounded-xl p-3 sm:p-4 shadow-sm flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                    <div className="flex items-center gap-2.5">
                        <div className="p-2 bg-gradient-to-br from-emerald-500 to-teal-600 rounded-lg text-white shrink-0">
                            <ShieldCheck className="w-4 h-4 sm:w-5 sm:h-5" />
                        </div>
                        <div>
                            <h1 className="text-sm sm:text-base font-bold tracking-tight text-zinc-900">
                                Penalties Administration (Movement &amp; Attendance Absent)
                            </h1>
                            <p className="text-[11px] text-zinc-500">
                                Movement Overdue (৳20/day) &amp; Attendance Absent (৳30) verification, waivers, and account unlocks.
                            </p>
                        </div>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
                        <div className="flex items-center gap-1 bg-zinc-100 border border-zinc-200 rounded-lg p-0.5">
                            {[
                                { value: 'all', label: `All (${stats.total_count})` },
                                { value: 'movement_overdue', label: `Movement (${stats.movement_overdue_count ?? 0})` },
                                { value: 'attendance_absent', label: `Absent (${stats.attendance_absent_count ?? 0})` },
                            ].map((opt) => (
                                <button
                                    key={opt.value}
                                    type="button"
                                    onClick={() => {
                                        setPenaltyTypeFilter(opt.value);
                                        handleFilter(activeTab, perPage, opt.value);
                                    }}
                                    className={`px-2 py-1 rounded-md text-[11px] font-semibold transition-colors ${
                                        penaltyTypeFilter === opt.value
                                            ? 'bg-zinc-900 text-white'
                                            : 'text-zinc-600 hover:bg-white'
                                    }`}
                                >
                                    {opt.label}
                                </button>
                            ))}
                        </div>
                        {/* <Button
                            size="sm"
                            onClick={handleSyncPenalties}
                            disabled={isSyncing}
                            className="bg-indigo-600 hover:bg-indigo-700 text-white text-[11px] font-semibold h-8 px-3 rounded-lg"
                        >
                            <RefreshCw className={`w-3 h-3 mr-1.5 ${isSyncing ? 'animate-spin' : ''}`} />
                            {isSyncing ? 'Syncing...' : 'Sync Penalties'}
                        </Button> */}
                    </div>
                </div>

                {/* 2. COMPACT KPI CARDS */}
                <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2.5">
                    {[
                        { label: 'Unpaid / Locked', value: stats.unpaid_count, sub: null as string | null, color: 'text-slate-700', bg: 'bg-slate-100', Icon: Lock },
                        { label: 'Pending Verify', value: stats.pending_count, sub: null as string | null, color: 'text-amber-600', bg: 'bg-amber-50', Icon: Clock },
                        {
                            label: 'Paid (Collected)',
                            value: `৳${Number(paidStats?.total_amount ?? 0).toLocaleString()}`,
                            sub: `${stats.paid_count ?? stats.approved_count} paid`,
                            color: 'text-emerald-600',
                            bg: 'bg-emerald-50',
                            Icon: CheckCircle2,
                        },
                        {
                            label: 'Waived',
                            value: stats.waived_count ?? 0,
                            sub: `৳${Number(waivedStats?.total_amount ?? 0).toLocaleString()}`,
                            color: 'text-indigo-600',
                            bg: 'bg-indigo-50',
                            Icon: ShieldOff,
                        },
                        { label: 'Rejected', value: stats.rejected_count, sub: null as string | null, color: 'text-rose-600', bg: 'bg-rose-50', Icon: X },
                        {
                            label: 'Total Fine',
                            value: `৳${Number(stats.total_fine_amount || 0).toLocaleString()}`,
                            sub: `Paid: ৳${Number(paidStats?.total_amount ?? 0).toLocaleString()}`,
                            color: 'text-zinc-900',
                            bg: 'bg-zinc-100',
                            Icon: DollarSign,
                        },
                    ].map((card) => (
                        <Card key={card.label} className="bg-white border-zinc-200/80 shadow-2xs">
                            <CardContent className="p-2.5 flex items-center justify-between">
                                <div>
                                    <p className="text-[10px] text-zinc-500 font-medium">{card.label}</p>
                                    <p className={`text-sm sm:text-base font-bold mt-0.5 ${card.color}`}>{card.value}</p>
                                    {card.sub && <p className="text-[10px] text-zinc-500 font-medium">{card.sub}</p>}
                                </div>
                                <div className={`p-1.5 rounded-lg ${card.bg} ${card.color}`}>
                                    <card.Icon className="w-3.5 h-3.5" />
                                </div>
                            </CardContent>
                        </Card>
                    ))}
                </div>

                {/* 3. COMPACT FILTER BAR */}
                <Card className="bg-white border-zinc-200/80 shadow-2xs">
                    <div className="p-2.5">
                        <div className="flex items-center justify-between sm:hidden">
                            <Button
                                variant="outline"
                                size="sm"
                                onClick={() => setShowMobileFilters(!showMobileFilters)}
                                className="w-full justify-between text-[11px] h-8 border-zinc-200"
                            >
                                <span className="flex items-center">
                                    <SlidersHorizontal className="w-3 h-3 mr-1.5 text-emerald-600" />
                                    Filter Options
                                </span>
                                <Badge variant="secondary" className="text-[10px]">
                                    {showMobileFilters ? 'Hide' : 'Show'}
                                </Badge>
                            </Button>
                        </div>

                        <div className={`mt-2 sm:mt-0 ${showMobileFilters ? 'block' : 'hidden sm:block'}`}>
                            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-7 gap-2 items-end">
                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">Search</Label>
                                    <div className="relative">
                                        <Search className="absolute left-2 top-2 h-3.5 w-3.5 text-zinc-400" />
                                        <Input
                                            placeholder="Name, ID, Mobile..."
                                            value={search}
                                            onChange={(e) => setSearch(e.target.value)}
                                            onKeyDown={(e) => e.key === 'Enter' && handleFilter()}
                                            className="pl-7 h-8 text-[11px] rounded-lg"
                                        />
                                    </div>
                                </div>

                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">Branch</Label>
                                    <Select value={branchFilter} onValueChange={setBranchFilter}>
                                        <SelectTrigger className="h-8 text-[11px] rounded-lg">
                                            <SelectValue placeholder="All Branches" />
                                        </SelectTrigger>
                                        <SelectContent className="bg-white">
                                            <SelectItem value="all">All Branches</SelectItem>
                                            {branches?.map((b) => (
                                                <SelectItem key={b.id} value={String(b.id)}>
                                                    {b.name}
                                                </SelectItem>
                                            ))}
                                        </SelectContent>
                                    </Select>
                                </div>

                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">Status</Label>
                                    <Select value={statusFilter} onValueChange={setStatusFilter}>
                                        <SelectTrigger className="h-8 text-[11px] rounded-lg">
                                            <SelectValue placeholder="All Statuses" />
                                        </SelectTrigger>
                                        <SelectContent className="bg-white">
                                            <SelectItem value="all">All Statuses</SelectItem>
                                            <SelectItem value="unpaid">Unpaid / Locked</SelectItem>
                                            <SelectItem value="pending_verification">Pending</SelectItem>
                                            <SelectItem value="approved">Unlocked</SelectItem>
                                            <SelectItem value="rejected">Rejected</SelectItem>
                                        </SelectContent>
                                    </Select>
                                </div>

                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">Type</Label>
                                    <Select value={penaltyTypeFilter} onValueChange={setPenaltyTypeFilter}>
                                        <SelectTrigger className="h-8 text-[11px] rounded-lg">
                                            <SelectValue placeholder="All Types" />
                                        </SelectTrigger>
                                        <SelectContent className="bg-white">
                                            <SelectItem value="all">All Types</SelectItem>
                                            <SelectItem value="movement_overdue">Movement (৳20/d)</SelectItem>
                                            <SelectItem value="attendance_absent">Absent (৳30)</SelectItem>
                                        </SelectContent>
                                    </Select>
                                </div>

                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">From</Label>
                                    <Input type="date" value={startDate} onChange={(e) => setStartDate(e.target.value)} className="h-8 text-[11px] rounded-lg" />
                                </div>

                                <div className="space-y-1">
                                    <Label className="text-[10px] font-semibold text-zinc-600">To</Label>
                                    <Input type="date" value={endDate} onChange={(e) => setEndDate(e.target.value)} className="h-8 text-[11px] rounded-lg" />
                                </div>

                                <div className="flex items-center gap-1.5">
                                    <Button size="sm" onClick={() => handleFilter()} className="flex-1 bg-emerald-600 hover:bg-emerald-700 text-white h-8 text-[11px] font-semibold rounded-lg">
                                        <Filter className="w-3 h-3 mr-1" /> Apply
                                    </Button>
                                    <Button size="sm" variant="outline" onClick={handleResetFilters} className="h-8 px-2 text-zinc-600 border-zinc-200 rounded-lg" title="Reset">
                                        <RotateCcw className="w-3 h-3" />
                                    </Button>
                                </div>
                            </div>
                        </div>
                    </div>
                </Card>

                {/* 4. BULK ACTION BAR */}
                {selectedIds.length > 0 && (
                    <div className="sticky top-2 z-30 bg-indigo-950 text-white px-3 py-2 rounded-xl shadow-md flex flex-wrap items-center justify-between gap-2 text-[11px]">
                        <div className="flex items-center gap-2">
                            <Layers className="w-4 h-4 text-indigo-300" />
                            <span>
                                <strong>{selectedIds.length}</strong> selected · Total: <strong>৳{selectedTotalFine.toFixed(2)}</strong>
                            </span>
                        </div>
                        <div className="flex flex-wrap items-center gap-1.5">
                            <Button size="sm" onClick={openBulkPayModal} className="bg-emerald-500 hover:bg-emerald-600 text-white h-7 text-[11px]">
                                <Check className="w-3 h-3 mr-1" /> Bulk Pay
                            </Button>
                            <Button size="sm" onClick={openBulkWaiveModal} className="bg-indigo-500 hover:bg-indigo-600 text-white h-7 text-[11px]">
                                <ShieldOff className="w-3 h-3 mr-1" /> Bulk Waive
                            </Button>
                            <Button size="sm" onClick={openBulkRejectModal} variant="destructive" className="h-7 text-[11px]">
                                <X className="w-3 h-3 mr-1" /> Bulk Reject
                            </Button>
                            <Button size="sm" variant="ghost" onClick={handleClearSelection} className="text-indigo-200 hover:text-white h-7 text-[11px]">
                                Clear
                            </Button>
                        </div>
                    </div>
                )}

                {/* 5. MAIN TABS */}
                <Tabs value={activeTab} onValueChange={handleTabChange} className="w-full space-y-2.5">
                    <div className="flex flex-wrap items-center justify-between gap-2 bg-white p-1.5 rounded-xl border border-zinc-200/80 shadow-2xs">
                        <TabsList className="bg-zinc-100 p-0.5 rounded-lg flex overflow-x-auto whitespace-nowrap w-full sm:w-auto h-auto gap-0.5">
                            {[
                                { value: 'pending', label: 'Pending', count: stats.pending_count },
                                { value: 'unpaid', label: 'Locked', count: stats.unpaid_count },
                                { value: 'paid', label: 'Paid', count: stats.paid_count ?? stats.approved_count },
                                { value: 'waived', label: 'Waived', count: stats.waived_count ?? 0 },
                                { value: 'rejected', label: 'Rejected', count: stats.rejected_count },
                                { value: 'all', label: 'All', count: stats.total_count },
                            ].map((t) => (
                                <TabsTrigger
                                    key={t.value}
                                    value={t.value}
                                    className="text-[11px] font-semibold px-2.5 py-1 rounded-md data-[state=active]:bg-white data-[state=active]:shadow-2xs flex items-center gap-1"
                                >
                                    <span>{t.label}</span>
                                    <span className="px-1.5 py-0 bg-zinc-200/80 text-zinc-800 rounded-full text-[9px] font-bold">
                                        {t.count}
                                    </span>
                                </TabsTrigger>
                            ))}
                        </TabsList>

                        {activeTab === 'paid' && (
                            <Button size="sm" variant="outline" onClick={() => window.print()} className="h-7 text-[11px] border-emerald-200 text-emerald-700">
                                <Printer className="w-3 h-3 mr-1" /> Print Paid Report
                            </Button>
                        )}
                    </div>

                    <TabsContent value="pending" className="mt-0">
                        {renderTabTable(pendingPenalties, {
                            selectable: true,
                            showReject: true,
                            emptyText: 'No pending payment submissions.',
                        })}
                    </TabsContent>

                    <TabsContent value="unpaid" className="mt-0">
                        {renderTabTable(unpaidPenalties, {
                            selectable: true,
                            emptyText: 'No unpaid / locked penalties found.',
                        })}
                    </TabsContent>

                    <TabsContent value="paid" className="mt-0">
                        {renderTabTable(paidPenalties, {
                            emptyText: 'No paid penalty records found.',
                            summaryBar: (
                                <div className="bg-emerald-50/70 border-b border-emerald-100 px-3 py-2 flex flex-wrap items-center gap-4 text-[11px] text-emerald-900">
                                    <span>Paid Records: <strong>{paidStats?.count ?? 0}</strong></span>
                                    <span>Total Collected: <strong>৳{Number(paidStats?.total_amount ?? 0).toLocaleString()}</strong></span>
                                    <span>Total Days: <strong>{paidStats?.total_overdue_days ?? 0}</strong></span>
                                </div>
                            ),
                        })}
                    </TabsContent>

                    <TabsContent value="waived" className="mt-0">
                        {renderTabTable(waivedPenalties, {
                            emptyText: 'No waived penalty records found.',
                            summaryBar: (
                                <div className="bg-indigo-50/70 border-b border-indigo-100 px-3 py-2 flex flex-wrap items-center gap-4 text-[11px] text-indigo-900">
                                    <span>Waived Records: <strong>{waivedStats?.count ?? 0}</strong></span>
                                    <span>Total Waived: <strong>৳{Number(waivedStats?.total_amount ?? 0).toLocaleString()}</strong></span>
                                    <span>Total Days: <strong>{waivedStats?.total_overdue_days ?? 0}</strong></span>
                                </div>
                            ),
                        })}
                    </TabsContent>

                    <TabsContent value="rejected" className="mt-0">
                        {renderTabTable(rejectedPenalties, {
                            selectable: true,
                            emptyText: 'No rejected submissions found.',
                        })}
                    </TabsContent>

                    <TabsContent value="all" className="mt-0">
                        {renderTabTable(allPenalties, {
                            selectable: true,
                            showReject: true,
                            emptyText: 'No penalty records match your filters.',
                        })}
                    </TabsContent>
                </Tabs>
            </PageSurface>

            {/* PRINTABLE PAID REPORT SECTION */}
            <div id="printable-paid-report" className="hidden print:block p-0 bg-white text-black space-y-4">
                <div className="text-center border-b pb-3 mb-3">
                    <h1 className="text-base font-bold uppercase tracking-wider">Penalty Paid Statement</h1>
                    <p className="text-[11px] text-gray-600 mt-0.5">HR &amp; Attendance Management System</p>
                    <div className="flex justify-between items-center text-[10px] text-gray-600 mt-2 pt-2 border-t">
                        <span><strong>Branch:</strong> {selectedBranchName}</span>
                        <span><strong>Range:</strong> {startDate || 'Start'} to {endDate || 'Today'}</span>
                        <span><strong>Printed:</strong> {new Date().toLocaleString('en-GB')}</span>
                    </div>
                </div>
                <table className="w-full text-[10px] border-collapse border border-gray-400 table-fixed">
                    <thead>
                        <tr className="bg-gray-200 border-b border-gray-400 font-bold text-left">
                            <th className="p-1 border border-gray-400 text-center w-8">#</th>
                            <th className="p-1 border border-gray-400">Employee (ID)</th>
                            <th className="p-1 border border-gray-400">Branch</th>
                            <th className="p-1 border border-gray-400">Reference</th>
                            <th className="p-1 border border-gray-400">Days</th>
                            <th className="p-1 border border-gray-400">Sender / Method</th>
                            <th className="p-1 border border-gray-400 text-right">Fine</th>
                            <th className="p-1 border border-gray-400">Approved</th>
                        </tr>
                    </thead>
                    <tbody>
                        {printablePaidList.map((item, idx) => (
                            <tr key={item.id} className="border-b border-gray-300">
                                <td className="p-1 border border-gray-300 text-center">{idx + 1}</td>
                                <td className="p-1 border border-gray-300 font-bold">{getEmployeeName(item.employee)} ({item.employee?.employee_id || 'N/A'})</td>
                                <td className="p-1 border border-gray-300">{item.employee?.branch?.name || 'Main Office'}</td>
                                <td className="p-1 border border-gray-300 font-mono">
                                    {isAbsentPenalty(item) ? `Absent (${item.absent_date ? item.absent_date.slice(0, 10) : 'N/A'})` : `#${item.movement?.id || 'N/A'}`}
                                </td>
                                <td className="p-1 border border-gray-300">{item.overdue_days}d</td>
                                <td className="p-1 border border-gray-300 font-mono">{item.sender_number || item.transaction_id || 'Cash'} ({item.payment_method?.toUpperCase() || '-'})</td>
                                <td className="p-1 border border-gray-300 text-right font-bold">{Math.round(Number(item.total_fine || 0)).toLocaleString()}</td>
                                <td className="p-1 border border-gray-300">{item.approver?.name || 'Admin'}</td>
                            </tr>
                        ))}
                    </tbody>
                </table>
            </div>

            {/* 1. SINGLE MARK AS PAID MODAL */}
            <Dialog open={!!payingPenalty} onOpenChange={(open) => !open && setPayingPenalty(null)}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-emerald-700 flex items-center">
                            <CheckCircle2 className="w-4 h-4 mr-1.5 text-emerald-600" />
                            <span>Mark Penalty as Paid &amp; Unlock</span>
                        </DialogTitle>
                        <DialogDescription className="text-zinc-600 text-xs">
                            Settle penalty for <strong className="text-zinc-900">{getEmployeeName(payingPenalty?.employee)}</strong> ({payingPenalty?.employee?.employee_id}).
                        </DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handlePaySubmit} className="space-y-3 pt-1">
                        <div className="bg-emerald-50/70 border border-emerald-200 rounded-lg p-2.5 flex items-center justify-between text-xs">
                            <span className="font-semibold text-emerald-800">{payingPenalty?.overdue_days} Day(s)</span>
                            <span className="text-base font-black text-emerald-700">৳ {Number(payingPenalty?.total_fine || 0).toFixed(2)}</span>
                        </div>
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Payment Method</Label>
                            <Select value={payData.payment_method} onValueChange={(val) => setPayData((prev) => ({ ...prev, payment_method: val, sender_number: val === 'cash' || val === 'direct' ? 'Cash Payment' : prev.sender_number }))}>
                                <SelectTrigger className="h-8 text-xs"><SelectValue /></SelectTrigger>
                                <SelectContent className="bg-white">
                                    <SelectItem value="cash">Cash</SelectItem>
                                    <SelectItem value="bkash">bKash</SelectItem>
                                    <SelectItem value="nagad">Nagad</SelectItem>
                                    <SelectItem value="rocket">Rocket</SelectItem>
                                    <SelectItem value="bank">Bank Transfer</SelectItem>
                                    <SelectItem value="direct">Direct Settlement</SelectItem>
                                </SelectContent>
                            </Select>
                        </div>
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Receipt / Sender / Trx</Label>
                            <Input value={payData.sender_number} onChange={(e) => setPayData('sender_number', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Remarks</Label>
                            <Input value={payData.admin_remarks} onChange={(e) => setPayData('admin_remarks', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setPayingPenalty(null)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={payProcessing} className="bg-emerald-600 hover:bg-emerald-700 text-white h-8 text-xs">
                                {payProcessing ? 'Processing...' : 'Confirm Paid & Unlock'}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>

            {/* 2. SINGLE WAIVE MODAL */}
            <Dialog open={!!waivingPenalty} onOpenChange={(open) => !open && setWaivingPenalty(null)}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-indigo-700 flex items-center">
                            <ShieldOff className="w-4 h-4 mr-1.5 text-indigo-600" />
                            <span>Waive Penalty Fine</span>
                        </DialogTitle>
                        <DialogDescription className="text-zinc-600 text-xs">
                            Waive ৳{Number(waivingPenalty?.total_fine || 0).toFixed(2)} for <strong>{getEmployeeName(waivingPenalty?.employee)}</strong>.
                        </DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handleWaiveSubmit} className="space-y-3 pt-1">
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Waive Reason / Remarks</Label>
                            <Input value={waiveData.admin_remarks} onChange={(e) => setWaiveData('admin_remarks', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setWaivingPenalty(null)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={waiveProcessing} className="bg-indigo-600 hover:bg-indigo-700 text-white h-8 text-xs">
                                {waiveProcessing ? 'Processing...' : 'Confirm Waive & Unlock'}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>

            {/* 3. SINGLE REJECT MODAL */}
            <Dialog open={!!rejectingPenalty} onOpenChange={(open) => !open && setRejectingPenalty(null)}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-rose-700 flex items-center">
                            <AlertTriangle className="w-4 h-4 mr-1.5" /> Reject Submission
                        </DialogTitle>
                        <DialogDescription className="text-zinc-600 text-xs">
                            Provide a reason so the employee can resubmit valid payment information.
                        </DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handleRejectSubmit} className="space-y-3 pt-1">
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Rejection Reason *</Label>
                            <Textarea value={rejectData.admin_remarks} onChange={(e) => setRejectData('admin_remarks', e.target.value)} className="text-xs" required />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setRejectingPenalty(null)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={rejectProcessing} variant="destructive" className="h-8 text-xs">
                                {rejectProcessing ? 'Rejecting...' : 'Reject'}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>

            {/* 4. BULK PAY MODAL */}
            <Dialog open={isBulkPayOpen} onOpenChange={setIsBulkPayOpen}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-emerald-700">Bulk Mark as Paid ({selectedIds.length})</DialogTitle>
                        <DialogDescription className="text-xs">Total: ৳{selectedTotalFine.toFixed(2)}</DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handleBulkSubmit} className="space-y-3 pt-1">
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Payment Method</Label>
                            <Select value={bulkData.payment_method} onValueChange={(val) => setBulkData('payment_method', val)}>
                                <SelectTrigger className="h-8 text-xs"><SelectValue /></SelectTrigger>
                                <SelectContent className="bg-white">
                                    <SelectItem value="cash">Cash</SelectItem>
                                    <SelectItem value="bkash">bKash</SelectItem>
                                    <SelectItem value="nagad">Nagad</SelectItem>
                                    <SelectItem value="direct">Direct</SelectItem>
                                </SelectContent>
                            </Select>
                        </div>
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Reference / Note</Label>
                            <Input value={bulkData.sender_number} onChange={(e) => setBulkData('sender_number', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Remarks</Label>
                            <Input value={bulkData.admin_remarks} onChange={(e) => setBulkData('admin_remarks', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setIsBulkPayOpen(false)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={bulkProcessing} className="bg-emerald-600 hover:bg-emerald-700 text-white h-8 text-xs">
                                {bulkProcessing ? 'Processing...' : `Confirm Paid (${selectedIds.length})`}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>

            {/* 5. BULK WAIVE MODAL */}
            <Dialog open={isBulkWaiveOpen} onOpenChange={setIsBulkWaiveOpen}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-indigo-700">Bulk Waive ({selectedIds.length})</DialogTitle>
                        <DialogDescription className="text-xs">Total Waived: ৳{selectedTotalFine.toFixed(2)}</DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handleBulkSubmit} className="space-y-3 pt-1">
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Remarks</Label>
                            <Input value={bulkData.admin_remarks} onChange={(e) => setBulkData('admin_remarks', e.target.value)} className="h-8 text-xs" />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setIsBulkWaiveOpen(false)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={bulkProcessing} className="bg-indigo-600 hover:bg-indigo-700 text-white h-8 text-xs">
                                {bulkProcessing ? 'Processing...' : `Confirm Waive (${selectedIds.length})`}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>

            {/* 6. BULK REJECT MODAL */}
            <Dialog open={isBulkRejectOpen} onOpenChange={setIsBulkRejectOpen}>
                <DialogContent className="bg-white border-zinc-200 text-zinc-900 max-w-md w-full p-4 rounded-xl">
                    <DialogHeader>
                        <DialogTitle className="text-sm font-bold text-rose-700">Bulk Reject ({selectedIds.length})</DialogTitle>
                        <DialogDescription className="text-xs">Reject payment submissions for selected records.</DialogDescription>
                    </DialogHeader>
                    <form onSubmit={handleBulkSubmit} className="space-y-3 pt-1">
                        <div className="space-y-1">
                            <Label className="text-xs font-semibold">Rejection Reason *</Label>
                            <Textarea value={bulkData.admin_remarks} onChange={(e) => setBulkData('admin_remarks', e.target.value)} className="text-xs" required />
                        </div>
                        <DialogFooter className="gap-2">
                            <Button type="button" variant="outline" size="sm" onClick={() => setIsBulkRejectOpen(false)} className="h-8 text-xs">Cancel</Button>
                            <Button type="submit" size="sm" disabled={bulkProcessing} variant="destructive" className="h-8 text-xs">
                                {bulkProcessing ? 'Rejecting...' : `Reject (${selectedIds.length})`}
                            </Button>
                        </DialogFooter>
                    </form>
                </DialogContent>
            </Dialog>
        </Layout>
    );
}
