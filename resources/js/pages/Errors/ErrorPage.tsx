import { useState } from 'react';
import { Head, Link, router } from '@inertiajs/react';
import {
    AlertCircle,
    ArrowLeft,
    ChevronDown,
    ChevronUp,
    Clock,
    FileQuestion,
    Gauge,
    Home,
    RefreshCw,
    ServerCrash,
    ShieldX,
    Wrench,
} from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';

interface ErrorPageProps {
    status: number;
    title: string;
    title_bn: string;
    reason: string;
    suggestion: string;
    path?: string | null;
    error_id?: string | null;
    debug?: {
        exception: string;
        message: string;
        location: string;
    } | null;
}

const STATUS_META: Record<
    number,
    {
        Icon: typeof AlertCircle;
        accentBg: string;
        accentText: string;
        badgeClass: string;
        borderClass: string;
    }
> = {
    401: {
        Icon: ShieldX,
        accentBg: 'bg-amber-50',
        accentText: 'text-amber-600',
        badgeClass: 'bg-amber-100 text-amber-800 border-amber-200',
        borderClass: 'border-amber-200',
    },
    403: {
        Icon: ShieldX,
        accentBg: 'bg-rose-50',
        accentText: 'text-rose-600',
        badgeClass: 'bg-rose-100 text-rose-800 border-rose-200',
        borderClass: 'border-rose-200',
    },
    404: {
        Icon: FileQuestion,
        accentBg: 'bg-amber-50',
        accentText: 'text-amber-600',
        badgeClass: 'bg-amber-100 text-amber-800 border-amber-200',
        borderClass: 'border-amber-200',
    },
    419: {
        Icon: Clock,
        accentBg: 'bg-orange-50',
        accentText: 'text-orange-600',
        badgeClass: 'bg-orange-100 text-orange-800 border-orange-200',
        borderClass: 'border-orange-200',
    },
    429: {
        Icon: Gauge,
        accentBg: 'bg-purple-50',
        accentText: 'text-purple-600',
        badgeClass: 'bg-purple-100 text-purple-800 border-purple-200',
        borderClass: 'border-purple-200',
    },
    500: {
        Icon: ServerCrash,
        accentBg: 'bg-rose-50',
        accentText: 'text-rose-600',
        badgeClass: 'bg-rose-100 text-rose-800 border-rose-200',
        borderClass: 'border-rose-200',
    },
    502: {
        Icon: ServerCrash,
        accentBg: 'bg-rose-50',
        accentText: 'text-rose-600',
        badgeClass: 'bg-rose-100 text-rose-800 border-rose-200',
        borderClass: 'border-rose-200',
    },
    503: {
        Icon: Wrench,
        accentBg: 'bg-slate-100',
        accentText: 'text-slate-600',
        badgeClass: 'bg-slate-100 text-slate-800 border-slate-200',
        borderClass: 'border-slate-200',
    },
};

export default function ErrorPage({
    status,
    title,
    title_bn,
    reason,
    suggestion,
    path,
    error_id,
    debug,
}: ErrorPageProps) {
    const [showDebug, setShowDebug] = useState(false);

    const meta = STATUS_META[status] ?? {
        Icon: AlertCircle,
        accentBg: 'bg-slate-100',
        accentText: 'text-slate-600',
        badgeClass: 'bg-slate-100 text-slate-800 border-slate-200',
        borderClass: 'border-slate-200',
    };
    const Icon = meta.Icon;

    return (
        <div className="min-h-screen bg-zinc-50 text-zinc-900 flex items-center justify-center p-4 sm:p-6">
            <Head title={`${status} - ${title}`} />

            <div className={`w-full max-w-lg bg-white border ${meta.borderClass} rounded-2xl shadow-sm overflow-hidden`}>
                <div className="p-6 sm:p-7 space-y-5">
                    {/* Top Icon + Status */}
                    <div className="flex items-start gap-4">
                        <div className={`p-3.5 rounded-xl ${meta.accentBg} ${meta.accentText} shrink-0`}>
                            <Icon className="w-7 h-7" />
                        </div>
                        <div className="min-w-0 flex-1">
                            <div className="flex items-center gap-2 flex-wrap">
                                <Badge variant="outline" className={`${meta.badgeClass} text-xs font-black px-2.5 py-0.5`}>
                                    HTTP {status}
                                </Badge>
                                {error_id && (
                                    <span className="text-[11px] font-mono text-zinc-500">
                                        Ref: {error_id}
                                    </span>
                                )}
                            </div>
                            <h1 className="text-lg sm:text-xl font-bold text-zinc-900 mt-1.5 leading-snug">
                                {title}
                            </h1>
                            <p className="text-xs font-medium text-zinc-500 mt-0.5">{title_bn}</p>
                        </div>
                    </div>

                    {/* Why this error happened */}
                    <div className="rounded-xl border border-zinc-200 bg-zinc-50/80 p-4 space-y-2">
                        <div className="text-[11px] font-bold uppercase tracking-wider text-zinc-500">
                            কেন এই সমস্যা হয়েছে (Reason)
                        </div>
                        <p className="text-xs sm:text-sm font-semibold text-zinc-800 leading-relaxed">
                            {reason}
                        </p>
                        {path && (
                            <p className="text-[11px] text-zinc-500 font-mono truncate" title={path}>
                                URL: /{path.replace(/^\/+/, '')}
                            </p>
                        )}
                        <p className="text-xs text-zinc-600 pt-1 border-t border-zinc-200/70">
                            {suggestion}
                        </p>
                    </div>

                    {/* Technical Detail (Only shown for Super Admin or APP_DEBUG=true) */}
                    {debug && (
                        <div className="rounded-xl border border-rose-200 bg-rose-50/50 overflow-hidden">
                            <button
                                type="button"
                                onClick={() => setShowDebug((prev) => !prev)}
                                className="w-full px-3.5 py-2 flex items-center justify-between text-xs font-semibold text-rose-800 hover:bg-rose-50 transition-colors"
                            >
                                <span>Technical Details (Admin / Debug)</span>
                                {showDebug ? <ChevronUp className="w-4 h-4" /> : <ChevronDown className="w-4 h-4" />}
                            </button>
                            {showDebug && (
                                <div className="px-3.5 pb-3 pt-1 text-[11px] font-mono text-rose-950 space-y-1 border-t border-rose-200/70 break-all">
                                    <div><strong>Exception:</strong> {debug.exception}</div>
                                    <div><strong>Message:</strong> {debug.message || '(no message)'}</div>
                                    <div><strong>Location:</strong> {debug.location}</div>
                                </div>
                            )}
                        </div>
                    )}

                    {/* Action Buttons */}
                    <div className="flex flex-wrap items-center gap-2.5 pt-1">
                        <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            onClick={() => window.history.back()}
                            className="h-9 text-xs font-semibold border-zinc-300"
                        >
                            <ArrowLeft className="w-3.5 h-3.5 mr-1.5" />
                            পিছনে যান (Go Back)
                        </Button>

                        <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            onClick={() => router.reload()}
                            className="h-9 text-xs font-semibold border-zinc-300"
                        >
                            <RefreshCw className="w-3.5 h-3.5 mr-1.5" />
                            রিলোড করুন
                        </Button>

                        <Link
                            href="/dashboard"
                            className="inline-flex items-center justify-center h-9 px-4 rounded-md bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold transition-colors ml-auto"
                        >
                            <Home className="w-3.5 h-3.5 mr-1.5" />
                            ড্যাশবোর্ডে যান
                        </Link>
                    </div>
                </div>
            </div>
        </div>
    );
}
