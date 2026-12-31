<?php

namespace App\Services;

use App\Models\AssetCategory;
use App\Models\AssetDepreciationEntry;
use App\Models\AssetDisposal;
use App\Models\AssetFinancialYear;
use App\Models\AssetTransfer;
use App\Models\Branch;
use App\Models\FixedAsset;
use Carbon\Carbon;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class FixedAssetReportService
{
    public function __construct(
        private readonly FixedAssetDepreciationService $depreciation,
        private readonly FixedAssetReportPeriod $period,
    ) {}

    /**
     * @return array<string, mixed>
     */
    public function filtersFromRequest(Request $request, ?int $forcedBranchId = null): array
    {
        return [
            'financial_year_id' => $request->filled('financial_year_id') ? $request->integer('financial_year_id') : null,
            'branch_id' => $forcedBranchId ?? ($request->filled('branch_id') ? $request->integer('branch_id') : null),
            'asset_category_id' => $request->filled('asset_category_id') ? $request->integer('asset_category_id') : null,
            'status' => $request->filled('status') ? $request->string('status')->toString() : null,
            'date_from' => $request->input('date_from'),
            'date_to' => $request->input('date_to'),
            'year' => $request->filled('year') ? $request->integer('year') : (int) now()->year,
            'month' => $request->filled('month') ? $request->integer('month') : (int) now()->month,
        ];
    }

    /**
     * @param  array<string, mixed>  $config
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    public function build(string $slug, array $config, array $filters): array
    {
        $filters = $this->period->applyDefaults($filters, $config);
        $resolved = $this->period->resolve($filters, $config);
        $filters['date_from'] = $resolved['date_from'];
        $filters['date_to'] = $resolved['date_to'];

        $template = $config['template'] ?? 'generic';

        $payload = match ($template) {
            'asset-tracking' => $this->assetTracking($filters),
            'purchase-list' => $this->purchaseList($filters, $config['purchase_group'] ?? 'branch'),
            'disposal-list' => $this->disposalList($filters, $resolved['financial_year']),
            'depreciation-schedule' => $this->depreciationSchedule(
                $filters,
                $config['schedule_group'] ?? 'category',
                $config['schedule_variant'] ?? 'detail',
                $resolved['financial_year'],
            ),
            default => ['template' => $template, 'rows' => [], 'meta' => ['message' => 'Unknown report template.']],
        };

        $payload['period'] = [
            'label' => $resolved['label'],
            'date_from' => $resolved['date_from'],
            'date_to' => $resolved['date_to'],
            'financial_year_label' => $resolved['financial_year']?->label,
        ];

        return $this->attachMeta($payload);
    }

    /**
     * Default date range for reports that need one (current month).
     *
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    public function applyDefaultDateRange(array $filters, array $config): array
    {
        return $this->period->applyDefaults($filters, $config);
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    private function attachMeta(array $payload): array
    {
        $count = 0;
        if (! empty($payload['sections'])) {
            foreach ($payload['sections'] as $section) {
                $count += count($section['rows'] ?? []);
            }
        } else {
            $count = count($payload['rows'] ?? []);
        }

        $payload['meta'] = array_merge($payload['meta'] ?? [], ['row_count' => $count]);

        return $payload;
    }

    /**
     * Period plus applied filters (branch, category, status) for screen/print headers.
     *
     * @param  array<string, mixed>  $config
     * @param  array<string, mixed>  $filters
     */
    public function periodLabel(array $filters, array $config): string
    {
        $parts = [$this->periodCoreLabel($filters, $config)];

        if ($branch = $this->branchLabel($filters)) {
            $parts[] = 'Branch: '.$branch;
        }

        if ($category = $this->categoryLabel($filters)) {
            $parts[] = 'Category: '.$category;
        }

        if (! empty($filters['status'])) {
            $status = (string) $filters['status'];
            $parts[] = 'Status: '.(FixedAsset::STATUSES[$status] ?? $status);
        }

        return implode(' · ', $parts);
    }

    /**
     * Financial-year / date range only (no branch/category).
     *
     * @param  array<string, mixed>  $config
     * @param  array<string, mixed>  $filters
     */
    public function periodCoreLabel(array $filters, array $config): string
    {
        return $this->period->resolve($filters, $config)['label'];
    }

    /**
     * @param  array<string, mixed>  $filters
     */
    public function branchLabel(array $filters): ?string
    {
        if (empty($filters['branch_id'])) {
            return null;
        }

        $branch = Branch::query()
            ->whereKey((int) $filters['branch_id'])
            ->first(['id', 'name', 'branch_code']);

        if (! $branch) {
            return null;
        }

        $name = trim((string) $branch->name);
        $code = trim((string) ($branch->branch_code ?? ''));

        if ($name === '') {
            return null;
        }

        return $code !== '' ? "{$name} ({$code})" : $name;
    }

    /**
     * Left-side header label: "Branch: Name (Code)" or "Branch: All Branches".
     *
     * @param  array<string, mixed>  $filters
     */
    public function branchHeaderLabel(array $filters): string
    {
        $label = $this->branchLabel($filters);

        return 'Branch: '.($label ?: 'All Branches');
    }

    /**
     * @param  array<string, mixed>  $filters
     */
    public function categoryLabel(array $filters): ?string
    {
        if (empty($filters['asset_category_id'])) {
            return null;
        }

        $name = AssetCategory::query()->whereKey((int) $filters['asset_category_id'])->value('name');

        return $name ? (string) $name : null;
    }

    /**
     * Right-side meta for salary-sheet-style print headers (period + non-branch filters).
     *
     * @param  array<string, mixed>  $config
     * @param  array<string, mixed>  $filters
     */
    public function printMetaLabel(array $filters, array $config): string
    {
        $parts = [$this->periodCoreLabel($filters, $config)];

        if ($category = $this->categoryLabel($filters)) {
            $parts[] = 'Category: '.$category;
        }

        if (! empty($filters['status'])) {
            $status = (string) $filters['status'];
            $parts[] = 'Status: '.(FixedAsset::STATUSES[$status] ?? $status);
        }

        return implode(' · ', $parts);
    }

    /**
     * @param  Builder<FixedAsset>  $query
     * @param  array<string, mixed>  $filters
     */
    private function applyAssetFilters(Builder $query, array $filters, bool $excludeDisposed = false): void
    {
        if ($excludeDisposed) {
            $query->where('status', '!=', FixedAsset::STATUS_DISPOSED);
        }

        if ($filters['status'] ?? null) {
            $query->where('status', $filters['status']);
        }
        if ($filters['branch_id'] ?? null) {
            $query->where('branch_id', $filters['branch_id']);
        }
        if ($filters['asset_category_id'] ?? null) {
            $query->where('asset_category_id', $filters['asset_category_id']);
        }
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function assetNo(FixedAsset $a): string
    {
        return $a->manual_asset_code ?: $a->asset_tag;
    }

    private function assetLocation(FixedAsset $a): string
    {
        $parts = array_filter([
            $a->branch?->name,
            $a->floor_no ? 'Floor '.$a->floor_no : null,
            $a->room_no ? 'Room '.$a->room_no : null,
        ]);

        return implode(' / ', $parts) ?: '—';
    }

    private function formatDate(mixed $date): ?string
    {
        if (! $date) {
            return null;
        }

        return $this->period->formatDisplayDate($date instanceof Carbon ? $date->toDateString() : (string) $date);
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function assetTracking(array $filters): array
    {
        $query = FixedAsset::query()
            ->with([
                'category:id,code,name',
                'subCategory:id,code,name',
                'branch:id,name,branch_code',
                'purchase:id,voucher_no,ledger_no,description',
            ]);

        $this->applyAssetFilters($query, $filters);

        // Register for a FY/period: assets owned in the window (not only purchased inside it).
        if (($filters['date_from'] ?? null) && ($filters['date_to'] ?? null)) {
            $from = $filters['date_from'];
            $to = $filters['date_to'];
            $query->where(function ($q) use ($from, $to) {
                $q->whereNull('purchase_date')
                    ->orWhereDate('purchase_date', '<=', $to);
            })->where(function ($q) use ($from) {
                $q->where('status', '!=', FixedAsset::STATUS_DISPOSED)
                    ->orWhereNull('disposal_date')
                    ->orWhereDate('disposal_date', '>=', $from);
            });
        }

        $assets = $query->orderBy('branch_id')->orderBy('asset_tag')->get();

        $headers = [
            'Category', 'Sub Category', 'Asset No', 'Model No', 'Location', 'Purchase Date', 'Purchase Amount',
            'Current Book Value', 'Floor', 'Room', 'Voucher', 'Ledger', 'Description',
        ];

        $mapRow = function (FixedAsset $a) {
            return [
                'category' => $a->category?->name,
                'sub_category' => $a->subCategory?->name,
                'asset_no' => $this->assetNo($a),
                'model_no' => $a->model,
                'location' => $this->assetLocation($a),
                'purchase_date' => $this->formatDate($a->purchase_date),
                'purchase_amount' => $a->purchase_cost,
                'book_value' => $a->book_value,
                'floor' => $a->floor_no,
                'room' => $a->room_no,
                'voucher' => $a->voucher_no ?: $a->purchase?->voucher_no,
                'ledger' => $a->ledger_no ?: $a->purchase?->ledger_no,
                'description' => $a->description ?: $a->purchase?->description,
            ];
        };

        $totals = [
            'purchase_amount' => (float) $assets->sum('purchase_cost'),
            'book_value' => (float) $assets->sum('book_value'),
            'closing_value' => (float) $assets->sum('book_value'),
            'asset_count' => $assets->count(),
        ];

        $sections = $assets->groupBy(function (FixedAsset $a) {
            return $a->branch_id ?: 0;
        })->map(function ($items) use ($mapRow) {
            $branch = $items->first()?->branch;
            $title = ($branch?->branch_code ? "{$branch->branch_code} - " : '').($branch?->name ?? '—');
            return [
                '_branch_code' => (string) ($branch?->branch_code ?? '999999'),
                'title' => $title,
                'rows' => $items->map($mapRow)->values()->all(),
                'subtotal' => [
                    'asset_count' => $items->count(),
                    'purchase_amount' => (float) $items->sum('purchase_cost'),
                    'book_value' => (float) $items->sum('book_value'),
                    'closing_value' => (float) $items->sum('book_value'),
                ],
            ];
        });
        $sections = $this->sortBranchSections($sections, true);

        return [
            'template' => 'asset-tracking',
            'headers' => $headers,
            'sections' => $sections,
            'rows' => [],
            'totals' => $totals,
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function disposalList(array $filters, ?AssetFinancialYear $fy): array
    {
        $from = $filters['date_from'] ?? now()->startOfYear()->toDateString();
        $to = $filters['date_to'] ?? now()->endOfYear()->toDateString();

        $assets = FixedAsset::query()
            ->with(['branch:id,name,branch_code', 'category:id,code,name', 'subCategory:id,code,name'])
            ->where('status', FixedAsset::STATUS_DISPOSED)
            ->whereBetween('disposal_date', [$from, $to])
            ->when($filters['branch_id'] ?? null, fn ($q) => $q->where('branch_id', $filters['branch_id']))
            ->when($filters['asset_category_id'] ?? null, fn ($q) => $q->where('asset_category_id', $filters['asset_category_id']))
            ->orderBy('branch_id')
            ->orderBy('disposal_date')
            ->get();

        $headers = [
            'Category', 'Sub Category', 'Asset No', 'Branch',
            'Purchase Date', 'Purchase Amt', 'Opening Value', 'Depreciation',
            'Disposal/Write-Off', 'Closing Value',
        ];

        $totals = [
            'purchase_amount' => (float) $assets->sum('purchase_cost'),
            'opening_value' => (float) $assets->sum('purchase_cost'),
            'depreciation' => (float) $assets->sum('accumulated_depreciation'),
            'disposal_amount' => (float) $assets->sum('disposal_amount'),
            'closing_value' => (float) $assets->sum('book_value'),
            'asset_count' => $assets->count(),
        ];

        $sections = $assets->groupBy(function (FixedAsset $a) {
            return $a->branch_id ?: 0;
        })->map(function ($items) {
            $branch = $items->first()?->branch;
            $title = ($branch?->branch_code ? "{$branch->branch_code} - " : '').($branch?->name ?? '—');
            return [
                '_branch_code' => (string) ($branch?->branch_code ?? '999999'),
                'title' => $title,
                'rows' => $items->map(function (FixedAsset $a) {
                    return [
                        'category' => $a->category?->name,
                        'sub_category' => $a->subCategory?->name,
                        'asset_no' => $this->assetNo($a),
                        'branch' => $a->branch?->name,
                        'purchase_date' => $this->formatDate($a->purchase_date),
                        'purchase_amount' => $a->purchase_cost,
                        'opening_value' => (float) ($a->purchase_cost ?? 0),
                        'depreciation' => (float) ($a->accumulated_depreciation ?? 0),
                        'disposal_amount' => (float) ($a->disposal_amount ?? 0),
                        'closing_value' => $a->book_value,
                    ];
                })->values()->all(),
                'subtotal' => [
                    'asset_count' => $items->count(),
                    'purchase_amount' => (float) $items->sum('purchase_cost'),
                    'opening_value' => (float) $items->sum('purchase_cost'),
                    'depreciation' => (float) $items->sum('accumulated_depreciation'),
                    'disposal_amount' => (float) $items->sum('disposal_amount'),
                    'closing_value' => (float) $items->sum('book_value'),
                ],
            ];
        });
        $sections = $this->sortBranchSections($sections, true);

        return [
            'template' => 'disposal-list',
            'headers' => $headers,
            'sections' => $sections,
            'rows' => [],
            'totals' => $totals,
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function purchaseList(array $filters, string $groupBy): array
    {
        $query = FixedAsset::query()
            ->with([
                'category:id,code,name',
                'subCategory:id,code,name',
                'branch:id,name,branch_code',
                'purchase:id,voucher_no,ledger_no',
                'assetVendor:id,name',
            ])
            ->whereNotNull('purchase_date');

        $this->applyAssetFilters($query, $filters);

        if ($groupBy === 'month') {
            $year = (int) ($filters['year'] ?? now()->year);
            $month = (int) ($filters['month'] ?? now()->month);
            $query->whereYear('purchase_date', $year)->whereMonth('purchase_date', $month);
        } elseif ($filters['date_from'] ?? null && $filters['date_to'] ?? null) {
            $query->whereBetween('purchase_date', [$filters['date_from'], $filters['date_to']]);
        }

        $order = match ($groupBy) {
            'category' => ['asset_category_id', 'purchase_date', 'asset_tag'],
            'month' => ['purchase_date', 'branch_id', 'asset_tag'],
            default => ['branch_id', 'purchase_date', 'asset_tag'],
        };

        $assets = $query->orderBy($order[0])->orderBy($order[1])->orderBy($order[2])->get();

        $headers = [
            'Category', 'Sub Category', 'Asset No', 'Model No', 'Location', 'Purchase Date', 'Purchase Amount',
            'Closing Value', 'Vendor', 'Voucher No', 'Ledger No', 'Status',
        ];

        $mapRow = function (FixedAsset $a) {
            return [
                'category' => $a->category?->name,
                'sub_category' => $a->subCategory?->name,
                'asset_no' => $this->assetNo($a),
                'model_no' => $a->model,
                'location' => $this->assetLocation($a),
                'purchase_date' => $this->formatDate($a->purchase_date),
                'purchase_amount' => $a->purchase_cost,
                'closing_value' => $a->book_value,
                'vendor' => $a->vendor ?: $a->assetVendor?->name,
                'voucher_no' => $a->voucher_no ?: $a->purchase?->voucher_no,
                'ledger_no' => $a->ledger_no ?: $a->purchase?->ledger_no,
                'status' => FixedAsset::STATUSES[$a->status] ?? $a->status,
            ];
        };

        $totals = [
            'purchase_amount' => (float) $assets->sum('purchase_cost'),
            'closing_value' => (float) $assets->sum('book_value'),
            'asset_count' => $assets->count(),
        ];

        if (in_array($groupBy, ['branch', 'category', 'month'], true)) {
            $sections = $assets->groupBy(function (FixedAsset $a) use ($groupBy) {
                if ($groupBy === 'branch') {
                    return $a->branch_id ?: 0;
                }
                if ($groupBy === 'category') {
                    return $a->asset_category_id ?: 0;
                }
                return $a->purchase_date ? $a->purchase_date->format('Y-m') : 'unknown';
            })->map(function ($items) use ($groupBy, $mapRow) {
                $first = $items->first();
                $title = match ($groupBy) {
                    'branch' => ($first?->branch?->branch_code ? "{$first->branch->branch_code} - " : '').($first?->branch?->name ?? '—'),
                    'category' => ($first?->category?->code ? "{$first->category->code} - " : '').($first?->category?->name ?? '—'),
                    'month' => $first?->purchase_date ? $first->purchase_date->format('F Y') : 'Unknown Date',
                    default => '—',
                };
                return [
                    '_branch_code' => (string) ($first?->branch?->branch_code ?? '999999'),
                    'title' => $title,
                    'rows' => $items->map($mapRow)->values()->all(),
                    'subtotal' => [
                        'asset_count' => $items->count(),
                        'purchase_amount' => (float) $items->sum('purchase_cost'),
                        'closing_value' => (float) $items->sum('book_value'),
                    ],
                ];
            });

            $sections = $this->sortBranchSections($sections, $groupBy === 'branch');

            return [
                'template' => 'purchase-list',
                'purchase_group' => $groupBy,
                'headers' => $headers,
                'sections' => $sections,
                'rows' => [],
                'totals' => $totals,
            ];
        }

        return [
            'template' => 'purchase-list',
            'purchase_group' => $groupBy,
            'headers' => $headers,
            'rows' => $assets->map($mapRow)->all(),
            'totals' => $totals,
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function depreciationSchedule(array $filters, string $groupBy, string $variant, ?AssetFinancialYear $fy): array
    {
        if (! $fy) {
            return [
                'template' => 'depreciation-schedule',
                'schedule_variant' => $variant,
                'headers' => [],
                'rows' => [],
                'meta' => ['message' => 'Please select an active financial year.'],
            ];
        }

        return match ($variant) {
            'summary' => $this->depreciationScheduleMovement($filters, $groupBy, $fy),
            'audit' => $this->depreciationScheduleAudit($filters, $groupBy, $fy),
            default => $this->depreciationScheduleDetail($filters, $groupBy, $fy),
        };
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function depreciationScheduleDetail(array $filters, string $groupBy, AssetFinancialYear $fy): array
    {
        $halves = $this->period->fyHalves($fy);
        $query = FixedAsset::query()
            ->with(['category:id,code,name', 'subCategory:id,code,name', 'branch:id,name,branch_code'])
            ->where('purchase_cost', '>', 0);

        $this->applyAssetFilters($query, $filters);

        $assets = $query
            ->orderBy($groupBy === 'branch' ? 'branch_id' : 'asset_category_id')
            ->orderBy('asset_tag')
            ->get();

        $headers = [
            'Category', 'Sub Category', 'Asset No', 'Location', 'Purchase Date', 'Purchase Amount', 'Opening Value',
            'Addition Jul-Dec', 'Addition Jan-Jun', 'Depreciation Jul-Dec', 'Depreciation Jan-Jun', 'Closing Value',
        ];

        $sums = $this->depreciationSums($assets->pluck('id')->all(), [
            'before' => [0, $this->periodKey($fy->start_date) - 1],
            'h1' => [$this->periodKey($halves['h1'][0]), $this->periodKey($halves['h1'][1])],
            'h2' => [$this->periodKey($halves['h2'][0]), $this->periodKey($halves['h2'][1])],
        ]);

        $mapRow = function (FixedAsset $a) use ($halves, $fy, $sums) {
            $dep = $sums[$a->id] ?? [];
            $opening = $this->openingValueAt($a, $fy->start_date, $dep['before'] ?? 0.0);
            $addH1 = $this->purchaseAdditionBetween($a, $halves['h1'][0], $halves['h1'][1]);
            $addH2 = $this->purchaseAdditionBetween($a, $halves['h2'][0], $halves['h2'][1]);
            $depH1 = $dep['h1'] ?? 0.0;
            $depH2 = $dep['h2'] ?? 0.0;
            $closing = max(0, $opening + $addH1 + $addH2 - $depH1 - $depH2);

            return [
                'category' => $a->category?->name,
                'sub_category' => $a->subCategory?->name,
                'asset_no' => $this->assetNo($a),
                'location' => $this->assetLocation($a),
                'purchase_date' => $this->formatDate($a->purchase_date),
                'purchase_amount' => $a->purchase_cost,
                'opening_value' => $opening,
                'addition_h1' => $addH1,
                'addition_h2' => $addH2,
                'depreciation_h1' => $depH1,
                'depreciation_h2' => $depH2,
                'closing_value' => $closing,
            ];
        };

        $sections = $assets->groupBy(function (FixedAsset $a) use ($groupBy) {
            return $groupBy === 'branch' ? ($a->branch_id ?: 0) : ($a->asset_category_id ?: 0);
        })->map(function ($items) use ($groupBy, $mapRow) {
            $first = $items->first();
            $title = $groupBy === 'branch'
                ? (($first?->branch?->branch_code ? "{$first->branch->branch_code} - " : '').($first?->branch?->name ?? '—'))
                : (($first?->category?->code ? "{$first->category->code} - " : '').($first?->category?->name ?? '—'));
            $rows = $items->map($mapRow)->values()->all();
            return [
                '_branch_code' => (string) ($first?->branch?->branch_code ?? '999999'),
                'title' => $title,
                'rows' => $rows,
                'subtotal' => [
                    'asset_count' => count($rows),
                    'purchase_amount' => (float) collect($rows)->sum('purchase_amount'),
                    'opening_value' => (float) collect($rows)->sum('opening_value'),
                    'addition_h1' => (float) collect($rows)->sum('addition_h1'),
                    'addition_h2' => (float) collect($rows)->sum('addition_h2'),
                    'depreciation_h1' => (float) collect($rows)->sum('depreciation_h1'),
                    'depreciation_h2' => (float) collect($rows)->sum('depreciation_h2'),
                    'closing_value' => (float) collect($rows)->sum('closing_value'),
                ],
            ];
        });
        $allRows = $sections->flatMap(fn (array $section) => $section['rows'])->all();
        $sections = $this->sortBranchSections($sections, $groupBy === 'branch');

        return [
            'template' => 'depreciation-schedule',
            'schedule_variant' => 'detail',
            'schedule_group' => $groupBy,
            'headers' => $headers,
            'sections' => $sections,
            'rows' => [],
            'totals' => $this->sumScheduleTotals($allRows),
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function depreciationScheduleMovement(array $filters, string $groupBy, AssetFinancialYear $fy): array
    {
        $from = Carbon::parse($filters['date_from'] ?? $fy->start_date)->startOfDay();
        $to = Carbon::parse($filters['date_to'] ?? $fy->end_date)->endOfDay();
        $afterTo = $to->copy()->startOfMonth()->addMonth();

        $query = FixedAsset::query()
            ->with(['branch:id,name,branch_code', 'category:id,code,name', 'subCategory:id,code,name'])
            ->where(function ($q) use ($to) {
                $q->whereNull('purchase_date')
                    ->orWhere('purchase_date', '<=', $to->toDateString());
            })
            ->where(function ($q) use ($from) {
                $q->where('status', '!=', FixedAsset::STATUS_DISPOSED)
                    ->orWhereNull('disposal_date')
                    ->orWhere('disposal_date', '>=', $from->toDateString());
            });

        $this->applyAssetFilters($query, $filters);

        $assets = $query->orderBy($groupBy === 'branch' ? 'branch_id' : 'asset_category_id')->orderBy('asset_tag')->get();

        $headers = [
            'Category', 'Sub Category', 'Branch', 'Asset No', 'Purchase Date', 'Purchase Amount', 'Opening Value',
            'New Purchase', 'Transfer In', 'Addition Total', 'Depreciation', 'Disposal', 'Transfer Out',
            'Deduction Total', 'Cumulative Deduction', 'Closing Value', 'Passed Day',
        ];

        $assetIds = $assets->pluck('id')->all();
        $sums = $this->depreciationSums($assetIds, [
            'before' => [0, $this->periodKey($from) - 1],
            'period' => [$this->periodKey($from), $this->periodKey($to)],
            'cumulative' => [0, $this->periodKey($afterTo) - 1],
        ]);
        $transfers = $this->branchTransfers($assetIds, $from, $to);
        $passedUntil = min($to, now())->copy()->startOfDay();

        $mapRow = function (FixedAsset $a) use ($from, $to, $afterTo, $sums, $transfers, $passedUntil) {
            $dep = $sums[$a->id] ?? [];
            $opening = $this->openingValueAt($a, $from, $dep['before'] ?? 0.0);
            $newPurchase = $this->purchaseAdditionBetween($a, $from, $to);
            $transferIn = $this->transferValue($a, $transfers, 'to_branch_id');
            $transferOut = $this->transferValue($a, $transfers, 'from_branch_id');
            $depreciation = $dep['period'] ?? 0.0;
            $disposal = $this->disposalValue($a, $from, $to);
            $additionTotal = $newPurchase + $transferIn;
            $deductionTotal = $depreciation + $disposal + $transferOut;
            $closing = max(0, $opening + $additionTotal - $deductionTotal);
            $passedDays = $a->purchase_date ? max(0, (int) $a->purchase_date->copy()->startOfDay()->diffInDays($passedUntil)) : 0;

            return [
                'category' => $a->category?->name,
                'sub_category' => $a->subCategory?->name,
                'branch' => $a->branch?->name,
                'asset_no' => $this->assetNo($a),
                'purchase_date' => $this->formatDate($a->purchase_date),
                'purchase_amount' => $a->purchase_cost,
                'opening_value' => $opening,
                'new_purchase' => $newPurchase,
                'transfer_in' => $transferIn,
                'addition_total' => $additionTotal,
                'depreciation' => $depreciation,
                'disposal' => $disposal,
                'transfer_out' => $transferOut,
                'deduction_total' => $deductionTotal,
                'cumulative_deduction' => $this->depreciationBefore($a, $afterTo, $dep['cumulative'] ?? 0.0),
                'closing_value' => $closing,
                'passed_day' => $passedDays,
            ];
        };

        $sections = $assets->groupBy(function (FixedAsset $a) use ($groupBy) {
            return $groupBy === 'branch' ? ($a->branch_id ?: 0) : ($a->asset_category_id ?: 0);
        })->map(function ($items) use ($groupBy, $mapRow) {
            $first = $items->first();
            $title = $groupBy === 'branch'
                ? (($first?->branch?->branch_code ? "{$first->branch->branch_code} - " : '').($first?->branch?->name ?? '—'))
                : (($first?->category?->code ? "{$first->category->code} - " : '').($first?->category?->name ?? '—'));
            $rows = $items->map($mapRow)->values()->all();

            return [
                '_branch_code' => (string) ($first?->branch?->branch_code ?? '999999'),
                'title' => $title,
                'rows' => $rows,
                'subtotal' => [
                    'asset_count' => count($rows),
                    'purchase_amount' => (float) collect($rows)->sum('purchase_amount'),
                    'opening_value' => (float) collect($rows)->sum('opening_value'),
                    'new_purchase' => (float) collect($rows)->sum('new_purchase'),
                    'transfer_in' => (float) collect($rows)->sum('transfer_in'),
                    'addition_total' => (float) collect($rows)->sum('addition_total'),
                    'depreciation' => (float) collect($rows)->sum('depreciation'),
                    'disposal' => (float) collect($rows)->sum('disposal'),
                    'transfer_out' => (float) collect($rows)->sum('transfer_out'),
                    'deduction_total' => (float) collect($rows)->sum('deduction_total'),
                    'cumulative_deduction' => (float) collect($rows)->sum('cumulative_deduction'),
                    'closing_value' => (float) collect($rows)->sum('closing_value'),
                ],
            ];
        });
        $allRows = $sections->flatMap(fn (array $section) => $section['rows'])->all();
        $sections = $this->sortBranchSections($sections, $groupBy === 'branch');

        return [
            'template' => 'depreciation-schedule',
            'schedule_variant' => 'summary',
            'schedule_group' => $groupBy,
            'headers' => $headers,
            'sections' => $sections,
            'rows' => [],
            'totals' => $this->sumScheduleTotals($allRows),
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return array<string, mixed>
     */
    private function depreciationScheduleAudit(array $filters, string $groupBy, AssetFinancialYear $fy): array
    {
        $from = Carbon::parse($filters['date_from'] ?? $fy->start_date);
        $to = Carbon::parse($filters['date_to'] ?? $fy->end_date);
        $groupCol = $groupBy === 'branch' ? 'branch_id' : 'asset_category_id';

        $query = FixedAsset::query()->where('purchase_cost', '>', 0);
        $this->applyAssetFilters($query, $filters);

        $groups = $query->select($groupCol, DB::raw('COUNT(*) as asset_count'), DB::raw('COALESCE(SUM(purchase_cost),0) as purchase_total'))
            ->groupBy($groupCol)
            ->get();

        if ($groupBy === 'branch') {
            $branches = Branch::query()->whereIn('id', $groups->pluck('branch_id'))->orderBy('branch_code')->get();
            $labels = $branches->mapWithKeys(fn ($b) => [$b->id => ($b->branch_code ? "{$b->branch_code} - " : '').$b->name]);
            $branchIdOrder = $branches->pluck('id')->all();
            $groups = $groups->sortBy(fn ($g) => array_search($g->branch_id, $branchIdOrder, true))->values();
        } else {
            $categories = AssetCategory::query()->whereIn('id', $groups->pluck('asset_category_id'))->orderBy('code')->get();
            $labels = $categories->mapWithKeys(fn ($c) => [$c->id => ($c->code ? "{$c->code} - " : '').$c->name]);
            $catIdOrder = $categories->pluck('id')->all();
            $groups = $groups->sortBy(fn ($g) => array_search($g->asset_category_id, $catIdOrder, true))->values();
        }

        $assetQuery = FixedAsset::query()->where('purchase_cost', '>', 0);
        $this->applyAssetFilters($assetQuery, $filters);
        $allAssets = $assetQuery->get([
            'id',
            $groupCol,
            'purchase_date',
            'purchase_cost',
            'accumulated_depreciation',
            'book_value',
            'depreciation_rate',
            'disposal_date',
            'status',
            'last_depreciation_date',
        ]);
        $assetsByGroup = $allAssets->groupBy(fn (FixedAsset $a) => $a->$groupCol ?? 0);
        $sums = $this->depreciationSums($allAssets->pluck('id')->all(), [
            'before' => [0, $this->periodKey($from) - 1],
            'period' => [$this->periodKey($from), $this->periodKey($to)],
        ]);

        $sl = 0;
        $rows = $groups->map(function ($g) use ($groupCol, $labels, $from, $to, $assetsByGroup, $sums, &$sl) {
            $sl++;
            $id = $g->$groupCol;
            $assets = $assetsByGroup->get($id ?? 0, collect());

            // Gross cost opening (assets already purchased before FY start).
            $openingCost = $assets->sum(fn ($a) => $this->grossCostOpeningAt($a, $from));
            $addition = $assets->sum(fn ($a) => $this->purchaseAdditionBetween($a, $from, $to));
            $salesAdj = $assets->sum(fn ($a) => $this->disposalValue($a, $from, $to));
            $closingCost = max(0, $openingCost + $addition - $salesAdj);

            $openingDep = $assets->sum(fn ($a) => $this->depreciationBefore($a, $from, $sums[$a->id]['before'] ?? 0.0));
            $charged = $assets->sum(fn ($a) => $sums[$a->id]['period'] ?? 0.0);
            $depSalesAdj = $salesAdj > 0 ? $assets->where('status', FixedAsset::STATUS_DISPOSED)->sum('accumulated_depreciation') : 0;
            $closingDep = max(0, $openingDep + $charged - $depSalesAdj);
            $wdv = max(0, $closingCost - $closingDep);
            $rate = $assets->avg('depreciation_rate');

            return [
                'sl' => $sl,
                'group_label' => $labels[$id] ?? '—',
                'asset_count' => (int) $g->asset_count,
                'cost_opening' => $openingCost,
                'cost_addition' => $addition,
                'cost_sales_adj' => $salesAdj,
                'cost_closing' => $closingCost,
                'depreciation_rate' => $rate !== null ? (int) round((float) $rate) : null,
                'dep_opening' => $openingDep,
                'dep_charged' => $charged,
                'dep_sales_adj' => $depSalesAdj,
                'dep_closing' => $closingDep,
                'written_down_value' => $wdv,
            ];
        })->values()->all();

        $fyOpenLabel = 'Balance as on '.$this->period->formatDisplayDate($from->toDateString());
        $fyCloseLabel = 'Balance as on '.$this->period->formatDisplayDate($to->toDateString());

        return [
            'template' => 'depreciation-schedule',
            'schedule_variant' => 'audit',
            'schedule_group' => $groupBy,
            'fy_open_label' => $fyOpenLabel,
            'fy_close_label' => $fyCloseLabel,
            'headers' => [
                'Sl', $groupBy === 'branch' ? 'Branch' : 'Asset Category', 'Asset',
                $fyOpenLabel, 'Addition During The Period', 'Sales/Adj. During The Period', $fyCloseLabel,
                'Depreciation Rate',
                'Dep. '.$fyOpenLabel, 'Charged During This Period', 'Dep. Sales/Adj.', 'Dep. '.$fyCloseLabel,
                'Written Down Value',
            ],
            'rows' => $rows,
            'totals' => [
                'asset_count' => (int) collect($rows)->sum('asset_count'),
                'cost_opening' => (float) collect($rows)->sum('cost_opening'),
                'cost_addition' => (float) collect($rows)->sum('cost_addition'),
                'cost_sales_adj' => (float) collect($rows)->sum('cost_sales_adj'),
                'cost_closing' => (float) collect($rows)->sum('cost_closing'),
                'dep_opening' => (float) collect($rows)->sum('dep_opening'),
                'dep_charged' => (float) collect($rows)->sum('dep_charged'),
                'dep_sales_adj' => (float) collect($rows)->sum('dep_sales_adj'),
                'dep_closing' => (float) collect($rows)->sum('dep_closing'),
                'written_down_value' => (float) collect($rows)->sum('written_down_value'),
            ],
        ];
    }

    private function openingValueAt(FixedAsset $asset, Carbon $fyStart, float $postedBefore): float
    {
        if (! $asset->purchase_date || $asset->purchase_date->gte($fyStart)) {
            return 0;
        }

        if ($asset->status === FixedAsset::STATUS_DISPOSED
            && $asset->disposal_date
            && $asset->disposal_date->lt($fyStart)) {
            return 0;
        }

        $depBefore = $this->depreciationBefore($asset, $fyStart, $postedBefore);

        return max(0, (float) ($asset->purchase_cost ?? 0) - $depBefore);
    }

    /**
     * Gross (purchase) cost still on books at FY start — for audit cost columns.
     */
    private function grossCostOpeningAt(FixedAsset $asset, Carbon $fyStart): float
    {
        if (! $asset->purchase_date || $asset->purchase_date->gte($fyStart)) {
            return 0;
        }

        if ($asset->status === FixedAsset::STATUS_DISPOSED
            && $asset->disposal_date
            && $asset->disposal_date->lt($fyStart)) {
            return 0;
        }

        return (float) ($asset->purchase_cost ?? 0);
    }

    private function purchaseAdditionBetween(FixedAsset $asset, Carbon $from, Carbon $to): float
    {
        if (! $asset->purchase_date) {
            return 0;
        }

        return $asset->purchase_date->between($from->copy()->startOfDay(), $to->copy()->endOfDay())
            ? (float) ($asset->purchase_cost ?? 0)
            : 0;
    }

    /**
     * Depreciation up to (not including) the month of $before. Uses the posted entries when there are any.
     */
    private function depreciationBefore(FixedAsset $asset, Carbon $before, float $posted): float
    {
        if ($posted > 0) {
            return $posted;
        }

        // Legacy opening import: stamped accumulated depreciation is as-of last_depreciation_date.
        if ($asset->last_depreciation_date && $asset->last_depreciation_date->lt($before)) {
            return (float) ($asset->accumulated_depreciation ?? 0);
        }

        return 0;
    }

    /**
     * Posted depreciation per asset for each named window, in one query for the whole report.
     *
     * @param  list<int>  $assetIds
     * @param  array<string, array{0: int, 1: int}>  $windows  name => [first, last] period key, inclusive
     * @return array<int, array<string, float>>
     */
    private function depreciationSums(array $assetIds, array $windows): array
    {
        if ($assetIds === []) {
            return [];
        }

        $query = AssetDepreciationEntry::query()
            ->toBase()
            ->select('fixed_asset_id')
            ->whereIntegerInRaw('fixed_asset_id', $assetIds)
            ->groupBy('fixed_asset_id');

        foreach ($windows as $name => [$first, $last]) {
            $query->selectRaw(
                "SUM(CASE WHEN period_year * 100 + period_month BETWEEN ? AND ? THEN depreciation_amount ELSE 0 END) as sum_{$name}",
                [$first, $last],
            );
        }

        $sums = [];
        foreach ($query->get() as $row) {
            foreach (array_keys($windows) as $name) {
                $sums[$row->fixed_asset_id][$name] = (float) $row->{"sum_{$name}"};
            }
        }

        return $sums;
    }

    private function periodKey(Carbon $date): int
    {
        return $date->year * 100 + $date->month;
    }

    private function disposalValue(FixedAsset $asset, Carbon $from, Carbon $to): float
    {
        if ($asset->status !== FixedAsset::STATUS_DISPOSED || ! $asset->disposal_date) {
            return 0;
        }

        return $asset->disposal_date->between($from->copy()->startOfDay(), $to->copy()->endOfDay())
            ? (float) ($asset->purchase_cost ?? 0)
            : 0;
    }

    /**
     * Branch transfers inside the period, keyed by asset.
     *
     * @param  list<int>  $assetIds
     * @return \Illuminate\Support\Collection<int, \Illuminate\Support\Collection<int, \stdClass>>
     */
    private function branchTransfers(array $assetIds, Carbon $from, Carbon $to): \Illuminate\Support\Collection
    {
        return AssetTransfer::query()
            ->toBase()
            ->whereIntegerInRaw('fixed_asset_id', $assetIds)
            ->where('transfer_type', AssetTransfer::TYPE_BRANCH)
            ->whereBetween('transfer_date', [$from->toDateString(), $to->toDateString()])
            ->get(['fixed_asset_id', 'from_branch_id', 'to_branch_id'])
            ->groupBy('fixed_asset_id');
    }

    private function transferValue(FixedAsset $asset, \Illuminate\Support\Collection $transfers, string $branchColumn): float
    {
        $moved = $transfers->get($asset->id)?->contains(fn ($t) => (int) $t->{$branchColumn} === (int) $asset->branch_id);

        return $moved ? (float) ($asset->book_value ?? $asset->purchase_cost ?? 0) : 0;
    }

    /**
     * @param  list<array<string, mixed>>  $rows
     * @return array<string, float>
     */
    private function sumScheduleTotals(array $rows): array
    {
        $keys = [
            'purchase_amount', 'opening_value', 'addition_h1', 'addition_h2', 'depreciation_h1', 'depreciation_h2',
            'closing_value', 'new_purchase', 'transfer_in', 'addition_total', 'depreciation', 'disposal',
            'transfer_out', 'deduction_total', 'cumulative_deduction',
        ];

        $totals = [];
        foreach ($keys as $key) {
            $totals[$key] = (float) collect($rows)->sum($key);
        }

        return $totals;
    }

    /**
     * Helper to sort grouped sections by branch code naturally if grouped by branch.
     *
     * @param  \Illuminate\Support\Collection  $sections
     * @return array
     */
    private function sortBranchSections(\Illuminate\Support\Collection $sections, bool $isBranchGroup): array
    {
        if (! $isBranchGroup) {
            return $sections->values()->all();
        }

        return $sections->sortBy(function ($sec) {
            return (string) ($sec['_branch_code'] ?? $sec['title'] ?? '');
        }, SORT_NATURAL)->values()->map(function ($sec) {
            unset($sec['_branch_code']);
            return $sec;
        })->all();
    }
}
