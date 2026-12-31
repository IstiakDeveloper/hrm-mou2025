<?php

namespace App\Services;

use App\Models\AssetCategory;
use App\Models\AssetSubCategory;
use App\Models\Branch;
use App\Models\FixedAsset;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Generates asset codes in the register format, e.g. MOU-BHA-OFT-10.
 */
class FixedAssetTagService
{
    /**
     * @return list<string>
     */
    public function generate(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory = null, int $count = 1): array
    {
        $prefix = $this->prefixFor($branch, $category, $subCategory);
        $next = $this->lastNumber($branch, $category, $subCategory) + 1;

        $codes = [];
        for ($i = 0; $i < $count; $i++) {
            $codes[] = $prefix.($next + $i);
        }

        return $codes;
    }

    public function next(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory = null): string
    {
        return $this->generate($branch, $category, $subCategory)[0];
    }

    /**
     * Decide the tag and code for a new asset. A free register-style code typed or
     * previewed in the form is used for both; any other code is kept as the manual code only.
     *
     * @return array{asset_tag: string, manual_asset_code: string}
     */
    public function resolve(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory, ?string $requested, string $errorKey = 'manual_asset_code'): array
    {
        $requested = $this->normalize($requested);
        $prefix = $this->prefixFor($branch, $category, $subCategory);

        if ($requested !== '' && ! $this->isRegisterCode($requested)) {
            if ($message = $this->conflictMessage($requested)) {
                throw ValidationException::withMessages([$errorKey => $message]);
            }

            return [
                'asset_tag' => $this->next($branch, $category, $subCategory),
                'manual_asset_code' => $requested,
            ];
        }

        $matchesPrefix = $requested !== '' && Str::startsWith(Str::upper($requested), Str::upper($prefix));
        $code = $matchesPrefix ? $prefix.$this->number($requested) : null;
        if ($code === null || $this->isTaken($code)) {
            $code = $this->next($branch, $category, $subCategory);
        }

        return ['asset_tag' => $code, 'manual_asset_code' => $code];
    }

    /**
     * Trimmed, upper case, with the register's own spelling of the item code (MCh).
     */
    public function normalize(?string $code): string
    {
        $code = Str::upper(trim((string) $code));

        if ($this->isRegisterCode($code)) {
            foreach (config('fixed_asset_codes.sub_category_labels', []) as $plain => $label) {
                $code = preg_replace('/-'.preg_quote($plain, '/').'-(\d+)$/', '-'.$label.'-$1', $code);
            }
        }

        return $code;
    }

    /**
     * Another asset (deleted ones included) that already uses this code as its tag or manual code.
     */
    public function conflictFor(string $code, ?int $ignoreId = null): ?FixedAsset
    {
        $hasNumber = preg_match('/^(.+-)\d{1,15}$/', $code, $m) === 1;
        $stem = $hasNumber ? $m[1] : null;

        return FixedAsset::withTrashed()
            ->with(['branch' => fn ($q) => $q->withTrashed()])
            ->when($ignoreId, fn ($q) => $q->where('id', '!=', $ignoreId))
            ->where(function ($q) use ($code, $stem) {
                $q->where('asset_tag', $code)->orWhere('manual_asset_code', $code);
                if ($stem !== null) {
                    $q->orWhere('asset_tag', 'like', $stem.'%')->orWhere('manual_asset_code', 'like', $stem.'%');
                }
            })
            ->get()
            ->first(fn (FixedAsset $asset) => collect([$asset->asset_tag, $asset->manual_asset_code])->contains(
                fn ($used) => strcasecmp((string) $used, $code) === 0
                    || ($stem !== null && $this->numberAfter($used, $stem) === $this->number($code)),
            ));
    }

    /**
     * Message for the form when the code cannot be used, or null when it is free.
     */
    public function conflictMessage(string $code, ?int $ignoreId = null): ?string
    {
        $other = $this->conflictFor($code, $ignoreId);
        if (! $other) {
            return null;
        }

        $where = $other->branch?->name ? ", {$other->branch->name}" : '';
        $deleted = $other->trashed() ? ', deleted' : '';

        return "{$code} is already used by {$other->name} ({$other->asset_tag}{$where}{$deleted}).";
    }

    public function isRegisterCode(string $code): bool
    {
        $prefixes = implode('|', array_map(fn ($p) => preg_quote($p, '/'), $this->sharedPrefixes()));

        return preg_match('/^('.$prefixes.')-.+-[A-Z]{2,4}-\d+$/i', $code) === 1;
    }

    /**
     * True when the number is already used, whatever its zero padding (MOU-BHA-OFT-8 = MOU-BHA-OFT-08).
     */
    public function isTaken(string $code, ?int $ignoreId = null): bool
    {
        return $this->conflictFor($code, $ignoreId) !== null;
    }

    public function prefixFor(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory = null): string
    {
        return config('fixed_asset_codes.prefix').'-'.$this->stemFor($branch, $category, $subCategory);
    }

    public function branchAbbreviation(Branch $branch): string
    {
        $map = config('fixed_asset_codes.branches', []);
        if (isset($map[$branch->branch_code])) {
            return $map[$branch->branch_code];
        }

        $letters = Str::upper(preg_replace('/[^A-Za-z]/', '', Str::ascii((string) $branch->name)));
        for ($i = 2; $i < strlen($letters); $i++) {
            $candidate = substr($letters, 0, 2).$letters[$i];
            if (! in_array($candidate, $map, true)) {
                return $candidate;
            }
        }

        return 'BR'.$branch->id;
    }

    private function stemFor(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory): string
    {
        return $this->branchAbbreviation($branch).'-'.$this->itemCode($category, $subCategory).'-';
    }

    /**
     * Sub category code; without one, the category's only sub category, else the category code.
     */
    private function itemCode(AssetCategory $category, ?AssetSubCategory $subCategory): string
    {
        if (! $subCategory) {
            $subCategories = AssetSubCategory::query()->where('asset_category_id', $category->id)->limit(2)->get();
            $subCategory = $subCategories->count() === 1 ? $subCategories->first() : null;
        }

        $code = Str::upper(trim((string) ($subCategory?->code ?: $category->code)));

        return config('fixed_asset_codes.sub_category_labels', [])[$code] ?? $code;
    }

    private function lastNumber(Branch $branch, AssetCategory $category, ?AssetSubCategory $subCategory): int
    {
        $stem = $this->stemFor($branch, $category, $subCategory);
        $last = 0;

        foreach ($this->sharedPrefixes() as $prefix) {
            $full = $prefix.'-'.$stem;
            $assets = FixedAsset::withTrashed()
                ->where(fn ($q) => $q->where('asset_tag', 'like', $full.'%')->orWhere('manual_asset_code', 'like', $full.'%'))
                ->get(['asset_tag', 'manual_asset_code']);

            foreach ($assets as $asset) {
                $last = max($last, $this->numberAfter($asset->asset_tag, $full) ?? 0, $this->numberAfter($asset->manual_asset_code, $full) ?? 0);
            }
        }

        return $last;
    }

    private function number(string $code): int
    {
        return (int) Str::afterLast($code, '-');
    }

    private function numberAfter(?string $code, string $stem): ?int
    {
        return preg_match('/^'.preg_quote($stem, '/').'(\d+)$/i', (string) $code, $m) === 1 ? (int) $m[1] : null;
    }

    /**
     * @return list<string>
     */
    private function sharedPrefixes(): array
    {
        return config('fixed_asset_codes.shared_prefixes', ['MOU']);
    }
}
