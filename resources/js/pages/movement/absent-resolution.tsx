import React, { useState } from 'react';
import { Head, router, useForm } from '@inertiajs/react';
import {
    Briefcase,
    Calendar,
    CheckCircle2,
    Clock,
    FileText,
    LogOut,
    UserCheck,
    XCircle,
} from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';

interface AbsentPenaltyItem {
    id: number;
    absent_date: string | null;
    total_fine: number;
    employee_name?: string | null;
    branch_name?: string | null;
}

interface Props {
    penalties: AbsentPenaltyItem[];
}

export default function AbsentResolution({ penalties }: Props) {
    const current = penalties[0] ?? null;
    const [mode, setMode] = useState<'present' | 'absent_confirmed' | null>('present');

    const { data, setData, post, processing, errors } = useForm({
        penalty_id: current?.id ?? '',
        resolution_type: 'present' as 'present' | 'absent_confirmed',
        check_in: '09:00',
        check_out: '17:00',
        notes: '',
    });

    const handleLogout = () => {
        router.post(route('logout'));
    };

    const handleSubmitPresent = (e: React.FormEvent) => {
        e.preventDefault();
        if (!current) return;
        post(route('movement.penalty.resolve.submit'));
    };

    const handleConfirmAbsent = () => {
        if (!current) return;
        router.post(route('movement.penalty.resolve.submit'), {
            penalty_id: current.id,
            resolution_type: 'absent_confirmed',
            notes: data.notes || 'Confirmed absent by employee',
        });
    };

    if (!current) {
        return (
            <div className="min-h-screen bg-zinc-50 flex items-center justify-center p-4">
                <Head title="অনুপস্থিতি তথ্য সম্পন্ন" />
                <Card className="w-full max-w-md bg-white border-zinc-200 shadow-sm text-center">
                    <CardHeader>
                        <CheckCircle2 className="w-12 h-12 text-emerald-600 mx-auto mb-2" />
                        <CardTitle className="text-lg">সব তথ্য সম্পন্ন হয়েছে</CardTitle>
                        <CardDescription>আপনার অ্যাকাউন্ট এখন সম্পূর্ণ সচল।</CardDescription>
                    </CardHeader>
                    <CardContent>
                        <Button
                            className="w-full bg-emerald-600 hover:bg-emerald-700 text-white"
                            onClick={() => router.visit(route('dashboard'))}
                        >
                            ড্যাশবোর্ডে যান
                        </Button>
                    </CardContent>
                </Card>
            </div>
        );
    }

    const absentDate = current.absent_date || '';

    return (
        <div className="min-h-screen bg-zinc-50 text-zinc-900 flex flex-col justify-center items-center p-4 sm:p-6">
            <Head title="অনুপস্থিত দিনের তথ্য দিন" />

            <div className="w-full max-w-2xl space-y-4">
                {/* Header */}
                <div className="bg-white border border-emerald-200 rounded-xl p-4 shadow-sm flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3">
                        <div className="p-2.5 bg-emerald-50 border border-emerald-200 rounded-lg text-emerald-700">
                            <CheckCircle2 className="w-6 h-6" />
                        </div>
                        <div>
                            <div className="flex items-center gap-2 flex-wrap">
                                <h1 className="text-base font-bold text-zinc-900">
                                    জরিমানা পরিশোধিত — এখন অনুপস্থিত দিনের তথ্য দিন
                                </h1>
                                <Badge variant="outline" className="bg-amber-50 text-amber-800 border-amber-200 text-[10px]">
                                    বাকি {penalties.length} দিন
                                </Badge>
                            </div>
                            <p className="text-xs text-zinc-500 mt-0.5">
                                কাজ শুরু করার আগে অনুগ্রহ করে জানান <strong>{absentDate}</strong> তারিখে আপনি কী অবস্থায় ছিলেন।
                            </p>
                        </div>
                    </div>
                    <Button
                        variant="ghost"
                        size="sm"
                        onClick={handleLogout}
                        className="text-zinc-500 hover:text-zinc-900"
                        title="Logout"
                    >
                        <LogOut className="w-4 h-4" />
                    </Button>
                </div>

                {/* Date Summary & Action Options */}
                <Card className="bg-white border-zinc-200 shadow-sm overflow-hidden">
                    <CardHeader className="pb-3 border-b border-zinc-100 bg-zinc-50/70">
                        <div className="flex items-center justify-between flex-wrap gap-2">
                            <div className="flex items-center gap-2">
                                <Calendar className="w-4 h-4 text-rose-600" />
                                <CardTitle className="text-sm font-bold text-zinc-900">
                                    তারিখ: {absentDate}
                                </CardTitle>
                            </div>
                            <Badge variant="outline" className="bg-emerald-50 text-emerald-700 border-emerald-200 text-[11px]">
                                জরিমানা ৳{Number(current.total_fine).toFixed(0)} পরিশোধিত
                            </Badge>
                        </div>
                        <CardDescription className="text-xs text-zinc-500">
                            নিচের যেকোনো একটি অপশন সিলেক্ট করুন:
                        </CardDescription>
                    </CardHeader>

                    <CardContent className="p-5 space-y-5">
                        {/* 4 Option Buttons */}
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                            <button
                                type="button"
                                onClick={() => {
                                    setMode('present');
                                    setData('resolution_type', 'present');
                                }}
                                className={`p-3.5 rounded-xl border text-left transition-all flex items-start gap-3 ${
                                    mode === 'present'
                                        ? 'border-emerald-500 bg-emerald-50/60 ring-1 ring-emerald-500'
                                        : 'border-zinc-200 hover:bg-zinc-50'
                                }`}
                            >
                                <UserCheck className="w-5 h-5 text-emerald-600 shrink-0 mt-0.5" />
                                <div>
                                    <p className="text-xs font-bold text-zinc-900">Present (অফিসে ছিলাম)</p>
                                    <p className="text-[11px] text-zinc-500 mt-0.5">
                                        In Time ও Out Time দিয়ে হাজিরা দিন
                                    </p>
                                </div>
                            </button>

                            <button
                                type="button"
                                onClick={() =>
                                    router.visit(
                                        route('leave.applications.create', {
                                            start_date: absentDate,
                                            end_date: absentDate,
                                        })
                                    )
                                }
                                className="p-3.5 rounded-xl border border-zinc-200 hover:border-indigo-400 hover:bg-indigo-50/40 text-left transition-all flex items-start gap-3"
                            >
                                <FileText className="w-5 h-5 text-indigo-600 shrink-0 mt-0.5" />
                                <div>
                                    <p className="text-xs font-bold text-zinc-900">Leave (ছুটি নিয়েছিলাম)</p>
                                    <p className="text-[11px] text-zinc-500 mt-0.5">
                                        ঐ দিনের জন্য Leave আবেদন করুন
                                    </p>
                                </div>
                            </button>

                            <button
                                type="button"
                                onClick={() =>
                                    router.visit(
                                        route('movements.create', {
                                            date: absentDate,
                                        })
                                    )
                                }
                                className="p-3.5 rounded-xl border border-zinc-200 hover:border-sky-400 hover:bg-sky-50/40 text-left transition-all flex items-start gap-3"
                            >
                                <Briefcase className="w-5 h-5 text-sky-600 shrink-0 mt-0.5" />
                                <div>
                                    <p className="text-xs font-bold text-zinc-900">Movement (ফিল্ড/অফিশিয়াল কাজ)</p>
                                    <p className="text-[11px] text-zinc-500 mt-0.5">
                                        ঐ দিনের জন্য Movement তৈরি করুন
                                    </p>
                                </div>
                            </button>

                            <button
                                type="button"
                                onClick={() => {
                                    setMode('absent_confirmed');
                                    setData('resolution_type', 'absent_confirmed');
                                }}
                                className={`p-3.5 rounded-xl border text-left transition-all flex items-start gap-3 ${
                                    mode === 'absent_confirmed'
                                        ? 'border-rose-500 bg-rose-50/60 ring-1 ring-rose-500'
                                        : 'border-zinc-200 hover:bg-zinc-50'
                                }`}
                            >
                                <XCircle className="w-5 h-5 text-rose-600 shrink-0 mt-0.5" />
                                <div>
                                    <p className="text-xs font-bold text-zinc-900">Absent (অনুপস্থিত ছিলাম)</p>
                                    <p className="text-[11px] text-zinc-500 mt-0.5">
                                        অনুপস্থিত হিসেবে কনফার্ম করে এগিয়ে যান
                                    </p>
                                </div>
                            </button>
                        </div>

                        {/* Present Form: In Time & Out Time */}
                        {mode === 'present' && (
                            <form onSubmit={handleSubmitPresent} className="space-y-4 border-t border-zinc-100 pt-4">
                                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                                    <div className="space-y-1.5">
                                        <Label htmlFor="res-check-in" className="text-xs font-bold text-zinc-700 flex items-center gap-1.5">
                                            <Clock className="w-3.5 h-3.5 text-emerald-600" />
                                            কখন এসেছেন (In Time) *
                                        </Label>
                                        <Input
                                            id="res-check-in"
                                            type="time"
                                            required
                                            value={data.check_in}
                                            onChange={(e) => setData('check_in', e.target.value)}
                                            className="h-9 text-xs"
                                        />
                                        {errors.check_in && (
                                            <p className="text-[11px] text-rose-600">{errors.check_in}</p>
                                        )}
                                    </div>

                                    <div className="space-y-1.5">
                                        <Label htmlFor="res-check-out" className="text-xs font-bold text-zinc-700 flex items-center gap-1.5">
                                            <Clock className="w-3.5 h-3.5 text-rose-600" />
                                            কখন বের হয়েছেন (Out Time) *
                                        </Label>
                                        <Input
                                            id="res-check-out"
                                            type="time"
                                            required
                                            value={data.check_out}
                                            onChange={(e) => setData('check_out', e.target.value)}
                                            className="h-9 text-xs"
                                        />
                                        {errors.check_out && (
                                            <p className="text-[11px] text-rose-600">{errors.check_out}</p>
                                        )}
                                    </div>
                                </div>

                                <div className="space-y-1.5">
                                    <Label htmlFor="res-notes" className="text-xs font-bold text-zinc-700">
                                        কারণ / মন্তব্য (ঐচ্ছিক)
                                    </Label>
                                    <Textarea
                                        id="res-notes"
                                        rows={2}
                                        value={data.notes}
                                        onChange={(e) => setData('notes', e.target.value)}
                                        placeholder="যেমন: ডিভাইসে পাঞ্চ করতে ভুলে গিয়েছিলাম / নেটওয়ার্ক সমস্যা ছিল..."
                                        className="text-xs"
                                    />
                                </div>

                                <Button
                                    type="submit"
                                    disabled={processing}
                                    className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold h-10 text-xs"
                                >
                                    {processing ? 'সংরক্ষণ হচ্ছে...' : 'উপস্থিতি সাবমিট করুন ও কাজ শুরু করুন'}
                                </Button>
                            </form>
                        )}

                        {mode === 'absent_confirmed' && (
                            <div className="space-y-3 border-t border-zinc-100 pt-4">
                                <div className="space-y-1.5">
                                    <Label htmlFor="res-abs-notes" className="text-xs font-bold text-zinc-700">
                                        মন্তব্য (ঐচ্ছিক)
                                    </Label>
                                    <Textarea
                                        id="res-abs-notes"
                                        rows={2}
                                        value={data.notes}
                                        onChange={(e) => setData('notes', e.target.value)}
                                        placeholder="অনুপস্থিত থাকার কারণ লিখুন..."
                                        className="text-xs"
                                    />
                                </div>
                                <Button
                                    type="button"
                                    disabled={processing}
                                    onClick={handleConfirmAbsent}
                                    className="w-full bg-rose-600 hover:bg-rose-700 text-white font-bold h-10 text-xs"
                                >
                                    অনুপস্থিত কনফার্ম করুন ও কাজ শুরু করুন
                                </Button>
                            </div>
                        )}
                    </CardContent>
                </Card>
            </div>
        </div>
    );
}
