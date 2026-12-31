<?php

namespace App\Services;

use App\Models\AssetCategory;
use App\Models\AssetPurchase;
use App\Models\AssetPurchaseItem;
use App\Models\AssetSubCategory;
use App\Models\Branch;
use App\Models\FixedAsset;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AssetPurchaseService
{
    public function __construct(
        private readonly FixedAssetTagService $tagService,
    ) {}

    public function generatePurchaseNo(): string
    {
        $year = now()->format('Y');
        $prefix = "AP-{$year}-";

        $last = AssetPurchase::query()
            ->where('purchase_no', 'like', $prefix.'%')
            ->orderByDesc('id')
            ->value('purchase_no');

        $sequence = 1;
        if ($last && preg_match('/-(\d+)$/', $last, $matches)) {
            $sequence = ((int) $matches[1]) + 1;
        }

        return sprintf('%s%04d', $prefix, $sequence);
    }

    public function resolveDepreciationRate(?int $subCategoryId, int $categoryId): ?float
    {
        if ($subCategoryId) {
            $sub = AssetSubCategory::query()->with('category')->find($subCategoryId);
            if ($sub) {
                return $sub->resolvedDepreciationRate();
            }
        }

        $category = AssetCategory::query()->find($categoryId);

        return $category?->depreciation_rate !== null ? (float) $category->depreciation_rate : null;
    }

    /**
     * @param  array<string, mixed>  $header
     * @param  array<int, array<string, mixed>>  $items
     * @param  array<int, UploadedFile|null>  $photos  keyed by item index
     */
    public function createPurchase(array $header, array $items, array $photos, ?int $userId): AssetPurchase
    {
        return DB::transaction(function () use ($header, $items, $photos, $userId) {
            $branch = Branch::query()->findOrFail($header['branch_id']);
            $purchaseTotal = 0;

            $purchase = AssetPurchase::query()->create([
                'purchase_no' => $this->generatePurchaseNo(),
                'branch_id' => $header['branch_id'],
                'project_id' => $header['project_id'] ?? null,
                'vendor_id' => $header['vendor_id'] ?? null,
                'purchase_date' => $header['purchase_date'],
                'purchase_type' => $header['purchase_type'] ?? AssetPurchase::TYPE_NEW,
                'voucher_no' => $header['voucher_no'] ?? null,
                'ledger_no' => $header['ledger_no'] ?? null,
                'account_head' => $header['account_head'] ?? null,
                'description' => $header['description'] ?? null,
                'total_amount' => 0,
                'created_by' => $userId,
            ]);

            foreach ($items as $index => $itemData) {
                $category = AssetCategory::query()->findOrFail($itemData['asset_category_id']);
                $quantity = max(1, (int) ($itemData['quantity'] ?? 1));
                $unitAmount = (float) ($itemData['unit_purchase_amount'] ?? 0);
                $lineTotal = $unitAmount * $quantity;
                $purchaseTotal += $lineTotal;

                $depreciationRate = $this->resolveDepreciationRate(
                    $itemData['asset_sub_category_id'] ?? null,
                    $category->id,
                );

                $photoPath = null;
                if (! empty($photos[$index])) {
                    $photoPath = $photos[$index]->store('fixed-asset/purchases', 'public');
                }

                $purchaseItem = AssetPurchaseItem::query()->create([
                    'asset_purchase_id' => $purchase->id,
                    'asset_category_id' => $category->id,
                    'asset_sub_category_id' => $itemData['asset_sub_category_id'] ?? null,
                    'quantity' => $quantity,
                    'model_no' => $itemData['model_no'] ?? null,
                    'depreciation_rate' => $depreciationRate,
                    'unit_purchase_amount' => $unitAmount,
                    'total_amount' => $lineTotal,
                    'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                    'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                    'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                    'floor_no' => $itemData['floor_no'] ?? null,
                    'room_no' => $itemData['room_no'] ?? null,
                    'asset_custodian_id' => $itemData['asset_custodian_id'] ?? null,
                    'photo_path' => $photoPath,
                ]);

                $manualCodes = array_slice(array_pad($itemData['manual_asset_codes'] ?? [], $quantity, null), 0, $quantity);

                $subCategory = ($itemData['asset_sub_category_id'] ?? null)
                    ? AssetSubCategory::query()->find($itemData['asset_sub_category_id'])
                    : null;

                $assetName = $subCategory?->name ?? $category->name;
                if (! empty($itemData['model_no'])) {
                    $assetName .= ' — '.$itemData['model_no'];
                }

                $custodianId = $itemData['asset_custodian_id'] ?? null;
                $custodian = $custodianId ? \App\Models\AssetCustodian::query()->find($custodianId) : null;

                foreach ($manualCodes as $codeIndex => $manualCode) {
                    $codes = $this->tagService->resolve($branch, $category, $subCategory, $manualCode, "items.{$index}.manual_asset_codes");

                    FixedAsset::query()->create([
                        ...$codes,
                        'name' => $quantity > 1 ? "{$assetName} (#".($codeIndex + 1).')' : $assetName,
                        'asset_category_id' => $category->id,
                        'asset_sub_category_id' => $subCategory?->id,
                        'asset_purchase_id' => $purchase->id,
                        'asset_purchase_item_id' => $purchaseItem->id,
                        'branch_id' => $branch->id,
                        'project_id' => $header['project_id'] ?? null,
                        'vendor_id' => $header['vendor_id'] ?? null,
                        'status' => FixedAsset::STATUS_ACTIVE,
                        'description' => $header['description'] ?? null,
                        'model' => $itemData['model_no'] ?? null,
                        'purchase_date' => $header['purchase_date'],
                        'purchase_type' => $header['purchase_type'] ?? AssetPurchase::TYPE_NEW,
                        'purchase_cost' => $unitAmount,
                        'book_value' => $unitAmount,
                        'vendor' => null,
                        'invoice_no' => null,
                        'voucher_no' => $header['voucher_no'] ?? null,
                        'ledger_no' => $header['ledger_no'] ?? null,
                        'account_head' => $header['account_head'] ?? null,
                        'floor_no' => $itemData['floor_no'] ?? null,
                        'room_no' => $itemData['room_no'] ?? null,
                        'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                        'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                        'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                        'photo_path' => $photoPath,
                        'useful_life_years' => $category->default_useful_life_years,
                        'depreciation_method' => $category->depreciation_method ?? FixedAsset::DEPRECIATION_STRAIGHT_LINE,
                        'depreciation_rate' => $depreciationRate,
                        'accumulated_depreciation' => 0,
                        'depreciation_start_date' => $header['purchase_date'],
                        'asset_custodian_id' => $custodian?->id,
                        'custodian_employee_id' => $custodian?->employee_id,
                        'created_by' => $userId,
                    ]);
                }
            }

            $purchase->update(['total_amount' => $purchaseTotal]);

            return $purchase->load(['items.category', 'items.subCategory', 'branch', 'project', 'vendor']);
        });
    }

    /**
     * Delete purchase and its associated assets and items.
     */
    public function deletePurchase(AssetPurchase $purchase): void
    {
        DB::transaction(function () use ($purchase) {
            $assets = FixedAsset::query()->where('asset_purchase_id', $purchase->id)->get();
            foreach ($assets as $asset) {
                if ($asset->photo_path && \Illuminate\Support\Facades\Storage::disk('public')->exists($asset->photo_path)) {
                    \Illuminate\Support\Facades\Storage::disk('public')->delete($asset->photo_path);
                }
                $asset->delete();
            }

            foreach ($purchase->items as $item) {
                if ($item->photo_path && \Illuminate\Support\Facades\Storage::disk('public')->exists($item->photo_path)) {
                    \Illuminate\Support\Facades\Storage::disk('public')->delete($item->photo_path);
                }
                $item->delete();
            }

            $purchase->delete();
        });
    }

    /**
     * Update an existing purchase header and its items / fixed assets.
     */
    public function updatePurchase(AssetPurchase $purchase, array $header, array $items, array $photos, ?int $userId): AssetPurchase
    {
        return DB::transaction(function () use ($purchase, $header, $items, $photos, $userId) {
            $branch = Branch::query()->findOrFail($header['branch_id']);
            $purchaseTotal = 0;

            $purchase->update([
                'branch_id' => $header['branch_id'],
                'project_id' => $header['project_id'] ?? null,
                'vendor_id' => $header['vendor_id'] ?? null,
                'purchase_date' => $header['purchase_date'],
                'purchase_type' => $header['purchase_type'] ?? AssetPurchase::TYPE_NEW,
                'voucher_no' => $header['voucher_no'] ?? null,
                'ledger_no' => $header['ledger_no'] ?? null,
                'account_head' => $header['account_head'] ?? null,
                'description' => $header['description'] ?? null,
            ]);

            $existingItemIds = $purchase->items->pluck('id')->all();
            $processedItemIds = [];

            foreach ($items as $index => $itemData) {
                $itemId = !empty($itemData['id']) ? (int) $itemData['id'] : null;
                $category = AssetCategory::query()->findOrFail($itemData['asset_category_id']);
                $quantity = max(1, (int) ($itemData['quantity'] ?? 1));
                $unitAmount = (float) ($itemData['unit_purchase_amount'] ?? 0);
                $lineTotal = $unitAmount * $quantity;
                $purchaseTotal += $lineTotal;

                $depreciationRate = $this->resolveDepreciationRate(
                    $itemData['asset_sub_category_id'] ?? null,
                    $category->id,
                );

                $photoPath = null;
                if (! empty($photos[$index])) {
                    $photoPath = $photos[$index]->store('fixed-asset/purchases', 'public');
                }

                $subCategory = !empty($itemData['asset_sub_category_id'])
                    ? AssetSubCategory::query()->find($itemData['asset_sub_category_id'])
                    : null;

                $assetName = $subCategory?->name ?? $category->name;
                if (! empty($itemData['model_no'])) {
                    $assetName .= ' — '.$itemData['model_no'];
                }

                $custodianId = $itemData['asset_custodian_id'] ?? null;
                $custodian = $custodianId ? \App\Models\AssetCustodian::query()->find($custodianId) : null;

                if ($itemId && in_array($itemId, $existingItemIds, true)) {
                    $purchaseItem = AssetPurchaseItem::query()->find($itemId);
                    $itemUpdate = [
                        'asset_category_id' => $category->id,
                        'asset_sub_category_id' => $itemData['asset_sub_category_id'] ?? null,
                        'quantity' => $quantity,
                        'model_no' => $itemData['model_no'] ?? null,
                        'depreciation_rate' => $depreciationRate,
                        'unit_purchase_amount' => $unitAmount,
                        'total_amount' => $lineTotal,
                        'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                        'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                        'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                        'floor_no' => $itemData['floor_no'] ?? null,
                        'room_no' => $itemData['room_no'] ?? null,
                        'asset_custodian_id' => $itemData['asset_custodian_id'] ?? null,
                    ];
                    if ($photoPath) {
                        $itemUpdate['photo_path'] = $photoPath;
                    }
                    $purchaseItem->update($itemUpdate);
                    $processedItemIds[] = $itemId;

                    $assets = FixedAsset::query()->where('asset_purchase_item_id', $purchaseItem->id)->get();
                    $manualCodes = $itemData['manual_asset_codes'] ?? [];

                    foreach ($assets as $codeIndex => $asset) {
                        $codes = $this->codesForUpdate($asset, $manualCodes[$codeIndex] ?? null, "items.{$index}.manual_asset_codes");
                        $assetUpdate = [
                            'name' => count($assets) > 1 ? "{$assetName} (#".($codeIndex + 1).')' : $assetName,
                            ...$codes,
                            'asset_category_id' => $category->id,
                            'asset_sub_category_id' => $subCategory?->id,
                            'branch_id' => $branch->id,
                            'project_id' => $header['project_id'] ?? null,
                            'vendor_id' => $header['vendor_id'] ?? null,
                            'description' => $header['description'] ?? null,
                            'model' => $itemData['model_no'] ?? null,
                            'purchase_date' => $header['purchase_date'],
                            'purchase_type' => $header['purchase_type'] ?? AssetPurchase::TYPE_NEW,
                            'purchase_cost' => $unitAmount,
                            'book_value' => $unitAmount,
                            'voucher_no' => $header['voucher_no'] ?? null,
                            'ledger_no' => $header['ledger_no'] ?? null,
                            'account_head' => $header['account_head'] ?? null,
                            'floor_no' => $itemData['floor_no'] ?? null,
                            'room_no' => $itemData['room_no'] ?? null,
                            'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                            'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                            'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                            'depreciation_rate' => $depreciationRate,
                            'depreciation_start_date' => $header['purchase_date'],
                            'asset_custodian_id' => $custodian?->id,
                            'custodian_employee_id' => $custodian?->employee_id,
                        ];
                        if ($photoPath) {
                            $assetUpdate['photo_path'] = $photoPath;
                        }
                        $asset->update($assetUpdate);
                    }
                } else {
                    $purchaseItem = AssetPurchaseItem::query()->create([
                        'asset_purchase_id' => $purchase->id,
                        'asset_category_id' => $category->id,
                        'asset_sub_category_id' => $itemData['asset_sub_category_id'] ?? null,
                        'quantity' => $quantity,
                        'model_no' => $itemData['model_no'] ?? null,
                        'depreciation_rate' => $depreciationRate,
                        'unit_purchase_amount' => $unitAmount,
                        'total_amount' => $lineTotal,
                        'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                        'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                        'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                        'floor_no' => $itemData['floor_no'] ?? null,
                        'room_no' => $itemData['room_no'] ?? null,
                        'asset_custodian_id' => $itemData['asset_custodian_id'] ?? null,
                        'photo_path' => $photoPath,
                    ]);
                    $processedItemIds[] = $purchaseItem->id;

                    $manualCodes = array_slice(array_pad($itemData['manual_asset_codes'] ?? [], $quantity, null), 0, $quantity);

                    foreach ($manualCodes as $codeIndex => $manualCode) {
                        $codes = $this->tagService->resolve($branch, $category, $subCategory, $manualCode, "items.{$index}.manual_asset_codes");

                        FixedAsset::query()->create([
                            ...$codes,
                            'name' => $quantity > 1 ? "{$assetName} (#".($codeIndex + 1).')' : $assetName,
                            'asset_category_id' => $category->id,
                            'asset_sub_category_id' => $subCategory?->id,
                            'asset_purchase_id' => $purchase->id,
                            'asset_purchase_item_id' => $purchaseItem->id,
                            'branch_id' => $branch->id,
                            'project_id' => $header['project_id'] ?? null,
                            'vendor_id' => $header['vendor_id'] ?? null,
                            'status' => FixedAsset::STATUS_ACTIVE,
                            'description' => $header['description'] ?? null,
                            'model' => $itemData['model_no'] ?? null,
                            'purchase_date' => $header['purchase_date'],
                            'purchase_type' => $header['purchase_type'] ?? AssetPurchase::TYPE_NEW,
                            'purchase_cost' => $unitAmount,
                            'book_value' => $unitAmount,
                            'voucher_no' => $header['voucher_no'] ?? null,
                            'ledger_no' => $header['ledger_no'] ?? null,
                            'account_head' => $header['account_head'] ?? null,
                            'floor_no' => $itemData['floor_no'] ?? null,
                            'room_no' => $itemData['room_no'] ?? null,
                            'is_insurance' => (bool) ($itemData['is_insurance'] ?? false),
                            'is_warranty' => (bool) ($itemData['is_warranty'] ?? false),
                            'is_guarantee' => (bool) ($itemData['is_guarantee'] ?? false),
                            'photo_path' => $photoPath,
                            'useful_life_years' => $category->default_useful_life_years,
                            'depreciation_method' => $category->depreciation_method ?? FixedAsset::DEPRECIATION_STRAIGHT_LINE,
                            'depreciation_rate' => $depreciationRate,
                            'accumulated_depreciation' => 0,
                            'depreciation_start_date' => $header['purchase_date'],
                            'asset_custodian_id' => $custodian?->id,
                            'custodian_employee_id' => $custodian?->employee_id,
                            'created_by' => $userId,
                        ]);
                    }
                }
            }

            $toDeleteIds = array_diff($existingItemIds, $processedItemIds);
            if (! empty($toDeleteIds)) {
                FixedAsset::query()->whereIn('asset_purchase_item_id', $toDeleteIds)->delete();
                AssetPurchaseItem::query()->whereIn('id', $toDeleteIds)->delete();
            }

            $purchase->update(['total_amount' => $purchaseTotal]);

            return $purchase->load(['items.category', 'items.subCategory', 'branch', 'project', 'vendor']);
        });
    }

    /**
     * An existing asset keeps its code unless a different one was submitted. The tag
     * follows the code while the two are the same, or when a register code is entered.
     *
     * @return array<string, string|null>
     */
    private function codesForUpdate(FixedAsset $asset, ?string $requested, string $errorKey): array
    {
        $code = $this->tagService->normalize($requested);
        if ($code === '' || strcasecmp($code, (string) $asset->manual_asset_code) === 0) {
            return ['manual_asset_code' => $asset->manual_asset_code];
        }

        if ($message = $this->tagService->conflictMessage($code, $asset->id)) {
            throw ValidationException::withMessages([$errorKey => $message]);
        }

        $moveTag = strcasecmp((string) $asset->asset_tag, (string) $asset->manual_asset_code) === 0
            || $this->tagService->isRegisterCode($code);
        if ($moveTag && mb_strlen($code) > 60) {
            throw ValidationException::withMessages([$errorKey => 'Asset code may not be longer than 60 characters.']);
        }

        return $moveTag
            ? ['asset_tag' => $code, 'manual_asset_code' => $code]
            : ['manual_asset_code' => $code];
    }
}
