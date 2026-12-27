import React, { useMemo, useState } from 'react';
import { Head } from '@inertiajs/react';
import Layout from '@/layouts/AdminLayout';
import { PageSurface } from '@/components/page-surface';
import { SectionSubNav, ADMINISTRATION_NAV_ITEMS } from '@/components/sections/section-sub-nav';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Badge } from '@/components/ui/badge';
import {
    Select,
    SelectContent,
    SelectItem,
    SelectTrigger,
    SelectValue,
} from '@/components/ui/select';
import {
    Check,
    Clock,
    Copy,
    Search,
    Terminal,
    X,
} from 'lucide-react';

type CommandArgument = {
    name: string;
    required: boolean;
    default: string | null;
    description: string;
};

type CommandOption = {
    name: string;
    shortcut: string | null;
    accept_value: boolean;
    default: string | null;
    description: string;
};

type ArtisanCommandItem = {
    id: number;
    code: string;
    name: string;
    title: string;
    category: string;
    description: string;
    copy_command: string;
    usage: string;
    arguments: CommandArgument[];
    options: CommandOption[];
    is_custom: boolean;
    schedule: string | null;
    source: string | null;
};

type Props = {
    commands: ArtisanCommandItem[];
    stats: {
        custom: number;
        total: number;
        scheduled: number;
    };
};

async function copyToClipboard(text: string): Promise<boolean> {
    if (typeof navigator !== 'undefined' && navigator.clipboard?.writeText) {
        try {
            await navigator.clipboard.writeText(text);
            return true;
        } catch {
            // Fall through to legacy copy fallback.
        }
    }

    try {
        const textarea = document.createElement('textarea');
        textarea.value = text;
        textarea.setAttribute('readonly', '');
        textarea.style.position = 'fixed';
        textarea.style.left = '-9999px';
        document.body.appendChild(textarea);
        textarea.select();
        const ok = document.execCommand('copy');
        document.body.removeChild(textarea);
        return ok;
    } catch {
        return false;
    }
}

export default function ArtisanCommandsIndex({ commands, stats }: Props) {
    const [search, setSearch] = useState('');
    const [scope, setScope] = useState<'custom' | 'all'>('custom');
    const [category, setCategory] = useState<string>('all');
    const [copiedKey, setCopiedKey] = useState<string | null>(null);

    const scopedCommands = useMemo(() => {
        return scope === 'custom'
            ? commands.filter((cmd) => cmd.is_custom)
            : commands;
    }, [commands, scope]);

    const categories = useMemo(() => {
        const set = new Set<string>();
        scopedCommands.forEach((cmd) => set.add(cmd.category));
        return Array.from(set).sort((a, b) => a.localeCompare(b));
    }, [scopedCommands]);

    const filteredCommands = useMemo(() => {
        const query = search.trim().toLowerCase();

        return scopedCommands.filter((cmd) => {
            if (category !== 'all' && cmd.category !== category) {
                return false;
            }

            if (!query) {
                return true;
            }

            const haystack = [
                String(cmd.id),
                `#${cmd.id}`,
                cmd.code,
                cmd.title,
                cmd.name,
                cmd.description,
                cmd.category,
                cmd.usage,
                cmd.source ?? '',
                ...cmd.arguments.map((a) => `${a.name} ${a.description}`),
                ...cmd.options.map((o) => `${o.name} ${o.description}`),
            ]
                .join(' ')
                .toLowerCase();

            return haystack.includes(query);
        });
    }, [scopedCommands, category, search]);

    const handleCopy = async (key: string, text: string) => {
        const ok = await copyToClipboard(text);
        if (!ok) {
            return;
        }
        setCopiedKey(key);
        window.setTimeout(() => {
            setCopiedKey((prev) => (prev === key ? null : prev));
        }, 1800);
    };

    const handleScopeChange = (nextScope: 'custom' | 'all') => {
        setScope(nextScope);
        setCategory('all');
    };

    return (
        <Layout>
            <Head title="Artisan Commands" />

            <PageSurface>
                <div className="space-y-6">
                    <SectionSubNav items={ADMINISTRATION_NAV_ITEMS} />

                    <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
                        <div>
                            <h1 className="flex items-center gap-2 text-2xl font-bold tracking-tight text-slate-900">
                                <Terminal className="h-6 w-6 text-slate-700" />
                                Artisan Commands
                            </h1>
                            <p className="mt-1 text-sm text-slate-600">
                                Ready-made project Artisan commands with short details and one-click copy.
                            </p>
                        </div>

                        <div className="flex flex-wrap items-center gap-2">
                            <Badge variant="secondary" className="px-3 py-1 text-xs font-semibold">
                                Project: {stats.custom}
                            </Badge>
                            <Badge variant="outline" className="px-3 py-1 text-xs font-semibold">
                                Scheduled: {stats.scheduled}
                            </Badge>
                            <Badge variant="outline" className="px-3 py-1 text-xs font-semibold">
                                All Registered: {stats.total}
                            </Badge>
                        </div>
                    </div>

                    <Card>
                        <CardHeader className="pb-4">
                            <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
                                <div>
                                    <CardTitle className="text-base">Command Directory</CardTitle>
                                    <CardDescription>
                                        Showing {filteredCommands.length} of {scopedCommands.length} commands
                                    </CardDescription>
                                </div>

                                <div className="flex flex-wrap items-center gap-2">
                                    <div className="inline-flex rounded-lg border border-slate-200 bg-slate-50 p-0.5">
                                        <button
                                            type="button"
                                            onClick={() => handleScopeChange('custom')}
                                            className={`rounded-md px-3 py-1.5 text-xs font-semibold transition ${
                                                scope === 'custom'
                                                    ? 'bg-white text-slate-900 shadow-2xs'
                                                    : 'text-slate-600 hover:text-slate-900'
                                            }`}
                                        >
                                            Project Commands ({stats.custom})
                                        </button>
                                        <button
                                            type="button"
                                            onClick={() => handleScopeChange('all')}
                                            className={`rounded-md px-3 py-1.5 text-xs font-semibold transition ${
                                                scope === 'all'
                                                    ? 'bg-white text-slate-900 shadow-2xs'
                                                    : 'text-slate-600 hover:text-slate-900'
                                            }`}
                                        >
                                            All Commands ({stats.total})
                                        </button>
                                    </div>
                                </div>
                            </div>

                            <div className="mt-3 flex flex-col gap-3 sm:flex-row">
                                <div className="relative flex-1">
                                    <Search className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-slate-400" />
                                    <Input
                                        value={search}
                                        onChange={(e) => setSearch(e.target.value)}
                                        placeholder="Search by Name, ID (e.g. CMD-01 or 1), command, or details..."
                                        className="pr-8 pl-9"
                                    />
                                    {search && (
                                        <button
                                            type="button"
                                            onClick={() => setSearch('')}
                                            className="absolute top-1/2 right-2.5 -translate-y-1/2 text-slate-400 hover:text-slate-600"
                                            aria-label="Clear search"
                                        >
                                            <X className="h-4 w-4" />
                                        </button>
                                    )}
                                </div>

                                <Select value={category} onValueChange={setCategory}>
                                    <SelectTrigger className="w-full sm:w-52">
                                        <SelectValue placeholder="All Categories" />
                                    </SelectTrigger>
                                    <SelectContent>
                                        <SelectItem value="all">All Categories</SelectItem>
                                        {categories.map((cat) => (
                                            <SelectItem key={cat} value={cat}>
                                                {cat}
                                            </SelectItem>
                                        ))}
                                    </SelectContent>
                                </Select>
                            </div>
                        </CardHeader>

                        <CardContent>
                            {filteredCommands.length === 0 ? (
                                <div className="rounded-xl border border-dashed border-slate-200 py-12 text-center">
                                    <Terminal className="mx-auto h-8 w-8 text-slate-400" />
                                    <p className="mt-2 text-sm font-medium text-slate-700">
                                        No matching artisan commands found.
                                    </p>
                                    <p className="mt-1 text-xs text-slate-500">
                                        Try clearing the search query or switching the category filter.
                                    </p>
                                </div>
                            ) : (
                                <div className="divide-y divide-slate-200 rounded-xl border border-slate-200 bg-white">
                                    {filteredCommands.map((cmd) => {
                                        const isBaseCopied = copiedKey === `base:${cmd.name}`;
                                        const isUsageCopied = copiedKey === `usage:${cmd.name}`;
                                        const hasParams = cmd.arguments.length > 0 || cmd.options.length > 0;

                                        return (
                                            <div
                                                key={cmd.name}
                                                className="flex flex-col gap-3 p-4 transition-colors hover:bg-slate-50/70 md:flex-row md:items-start md:justify-between"
                                            >
                                                <div className="min-w-0 flex-1 space-y-1.5">
                                                    <div className="flex flex-wrap items-center gap-2">
                                                        <Badge
                                                            variant="outline"
                                                            className="border-indigo-200 bg-indigo-50 font-mono text-[11px] font-bold text-indigo-700"
                                                        >
                                                            {cmd.code}
                                                        </Badge>
                                                        <h3 className="text-sm font-semibold text-slate-900">
                                                            {cmd.title}
                                                        </h3>
                                                        <Badge variant="secondary" className="text-[11px] font-medium">
                                                            {cmd.category}
                                                        </Badge>
                                                        {cmd.schedule && (
                                                            <Badge
                                                                variant="outline"
                                                                className="gap-1 border-amber-300 bg-amber-50 text-[11px] font-medium text-amber-800"
                                                            >
                                                                <Clock className="h-3 w-3" />
                                                                Cron: {cmd.schedule}
                                                            </Badge>
                                                        )}
                                                        {!cmd.is_custom && (
                                                            <Badge variant="outline" className="text-[11px] text-slate-500">
                                                                Framework
                                                            </Badge>
                                                        )}
                                                    </div>

                                                    <div className="flex flex-wrap items-center gap-2">
                                                        <code className="rounded-md bg-slate-900 px-2.5 py-1 font-mono text-xs font-semibold text-emerald-300">
                                                            {cmd.copy_command}
                                                        </code>
                                                    </div>

                                                    <p className="text-sm text-slate-600">{cmd.description}</p>

                                                    {hasParams && (
                                                        <div className="flex flex-wrap gap-1.5 pt-1">
                                                            {cmd.arguments.map((arg) => (
                                                                <span
                                                                    key={`arg-${cmd.name}-${arg.name}`}
                                                                    title={arg.description || undefined}
                                                                    className="inline-flex items-center rounded border border-blue-200 bg-blue-50 px-2 py-0.5 font-mono text-[11px] text-blue-800"
                                                                >
                                                                    {arg.required ? `<${arg.name}>` : `[${arg.name}]`}
                                                                    {arg.description ? `: ${arg.description}` : ''}
                                                                </span>
                                                            ))}
                                                            {cmd.options.map((opt) => (
                                                                <span
                                                                    key={`opt-${cmd.name}-${opt.name}`}
                                                                    title={opt.description || undefined}
                                                                    className="inline-flex items-center rounded border border-slate-200 bg-slate-100 px-2 py-0.5 font-mono text-[11px] text-slate-700"
                                                                >
                                                                    --{opt.name}
                                                                    {opt.accept_value ? '=' : ''}
                                                                    {opt.description ? `: ${opt.description}` : ''}
                                                                </span>
                                                            ))}
                                                        </div>
                                                    )}

                                                    {cmd.source && (
                                                        <p className="font-mono text-[11px] text-slate-400">
                                                            {cmd.source}
                                                        </p>
                                                    )}
                                                </div>

                                                <div className="flex shrink-0 flex-wrap items-center gap-2 md:pt-0.5">
                                                    <Button
                                                        type="button"
                                                        size="sm"
                                                        variant={isBaseCopied ? 'default' : 'outline'}
                                                        onClick={() => handleCopy(`base:${cmd.name}`, cmd.copy_command)}
                                                        className="gap-1.5"
                                                    >
                                                        {isBaseCopied ? (
                                                            <>
                                                                <Check className="h-3.5 w-3.5" />
                                                                Copied
                                                            </>
                                                        ) : (
                                                            <>
                                                                <Copy className="h-3.5 w-3.5" />
                                                                Copy
                                                            </>
                                                        )}
                                                    </Button>

                                                    {hasParams && (
                                                        <Button
                                                            type="button"
                                                            size="sm"
                                                            variant={isUsageCopied ? 'default' : 'ghost'}
                                                            onClick={() => handleCopy(`usage:${cmd.name}`, cmd.usage)}
                                                            className="gap-1.5 text-xs"
                                                            title={cmd.usage}
                                                        >
                                                            {isUsageCopied ? (
                                                                <>
                                                                    <Check className="h-3.5 w-3.5" />
                                                                    Copied Full
                                                                </>
                                                            ) : (
                                                                <>
                                                                    <Copy className="h-3.5 w-3.5" />
                                                                    Copy w/ Options
                                                                </>
                                                            )}
                                                        </Button>
                                                    )}
                                                </div>
                                            </div>
                                        );
                                    })}
                                </div>
                            )}
                        </CardContent>
                    </Card>
                </div>
            </PageSurface>
        </Layout>
    );
}
