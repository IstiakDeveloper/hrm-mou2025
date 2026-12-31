<?php

use App\Models\AssetCategory;
use App\Models\AssetSubCategory;
use App\Models\Branch;
use App\Models\FixedAsset;
use App\Services\AssetPurchaseService;
use App\Services\FixedAssetTagService;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\ValidationException;

beforeEach(function () {
    Schema::create('branches', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('branch_code')->unique();
        $table->softDeletes();
        $table->timestamps();
    });
    foreach (['asset_categories', 'asset_sub_categories'] as $name) {
        Schema::create($name, function (Blueprint $table) use ($name) {
            $table->id();
            if ($name === 'asset_sub_categories') {
                $table->unsignedBigInteger('asset_category_id');
            }
            $table->string('code');
            $table->string('name');
            $table->decimal('depreciation_rate', 8, 4)->nullable();
            $table->string('depreciation_method')->nullable();
            $table->integer('default_useful_life_years')->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });
    }
    Schema::create('projects', fn (Blueprint $table) => $table->id());
    Schema::create('asset_vendors', fn (Blueprint $table) => $table->id());
    Schema::create('asset_purchases', function (Blueprint $table) {
        $table->id();
        foreach (['purchase_no', 'branch_id', 'project_id', 'vendor_id', 'purchase_date', 'purchase_type', 'voucher_no', 'ledger_no', 'account_head', 'description', 'total_amount', 'created_by'] as $column) {
            $table->string($column)->nullable();
        }
        $table->softDeletes();
        $table->timestamps();
    });
    Schema::create('asset_purchase_items', function (Blueprint $table) {
        $table->id();
        foreach (['asset_purchase_id', 'asset_category_id', 'asset_sub_category_id', 'quantity', 'model_no', 'depreciation_rate', 'unit_purchase_amount', 'total_amount', 'is_insurance', 'is_warranty', 'is_guarantee', 'floor_no', 'room_no', 'asset_custodian_id', 'photo_path'] as $column) {
            $table->string($column)->nullable();
        }
        $table->timestamps();
    });
    Schema::create('fixed_assets', function (Blueprint $table) {
        $table->id();
        foreach ((new FixedAsset)->getFillable() as $column) {
            $column === 'asset_tag' ? $table->string($column)->unique() : $table->string($column)->nullable();
        }
        $table->softDeletes();
        $table->timestamps();
    });

    $this->branch = Branch::query()->create(['name' => 'Bhabanipur', 'branch_code' => '0004']);
    $this->furniture = AssetCategory::query()->forceCreate(['code' => 'FUR', 'name' => 'Furniture']);
    $this->table = AssetSubCategory::query()->forceCreate(['asset_category_id' => $this->furniture->id, 'code' => 'OFT', 'name' => "Officer's table"]);
    $this->chair = AssetSubCategory::query()->forceCreate(['asset_category_id' => $this->furniture->id, 'code' => 'ECH', 'name' => 'Executive Chair']);
    $this->money = AssetCategory::query()->forceCreate(['code' => 'MCH', 'name' => 'Money Check Machine']);
    AssetSubCategory::query()->forceCreate(['asset_category_id' => $this->money->id, 'code' => 'MCH', 'name' => 'Money Check Machine']);
    $this->tags = app(FixedAssetTagService::class);
    $this->asset = fn (string $tag, ?string $manual = null, array $extra = []) => FixedAsset::query()->create([
        'asset_tag' => $tag, 'manual_asset_code' => $manual ?? $tag, 'name' => 'x', 'branch_id' => $this->branch->id,
        'asset_category_id' => $this->furniture->id, 'asset_sub_category_id' => $this->table->id, ...$extra,
    ]);
});

test('codes use the register format and continue the running number', function () {
    expect($this->tags->next($this->branch, $this->money))->toBe('MOU-BHA-MCh-1');

    ($this->asset)('MOU-BHA-OFT-9');
    ($this->asset)('MOU-BHA-OFT-08');
    expect($this->tags->generate($this->branch, $this->furniture, $this->table, 2))->toBe(['MOU-BHA-OFT-10', 'MOU-BHA-OFT-11']);

    ($this->asset)('COAST-BHA-OFT-12');
    expect($this->tags->next($this->branch, $this->furniture, $this->table))->toBe('MOU-BHA-OFT-13');

    ($this->asset)('MOU-BHA-OFT-13')->delete();
    expect($this->tags->next($this->branch, $this->furniture, $this->table))->toBe('MOU-BHA-OFT-14');
});

test('head office and unmapped branches get an abbreviation', function () {
    $head = Branch::query()->create(['name' => 'Head Office', 'branch_code' => '0000']);
    $new = Branch::query()->create(['name' => 'Bhanga', 'branch_code' => '0099']);

    expect($this->tags->next($head, $this->furniture, $this->chair))->toBe('MOU-H/O-ECH-1')
        ->and($this->tags->branchAbbreviation($new))->toBe('BHN');
});

test('a taken preview code is replaced and a custom code is kept as the manual code', function () {
    ($this->asset)('MOU-BHA-OFT-08');

    expect($this->tags->resolve($this->branch, $this->furniture, $this->table, 'MOU-BHA-OFT-8')['asset_tag'])->toBe('MOU-BHA-OFT-9')
        ->and($this->tags->resolve($this->branch, $this->furniture, $this->table, 'MOU-BHA-OFT-20')['asset_tag'])->toBe('MOU-BHA-OFT-20')
        ->and($this->tags->resolve($this->branch, $this->furniture, $this->table, 'old-77'))
        ->toBe(['asset_tag' => 'MOU-BHA-OFT-9', 'manual_asset_code' => 'OLD-77']);
});

test('a purchase with repeated lines gives every asset its own matching code', function () {
    $item = ['asset_category_id' => $this->furniture->id, 'asset_sub_category_id' => $this->table->id, 'quantity' => 2, 'unit_purchase_amount' => 10, 'manual_asset_codes' => ['MOU-BHA-OFT-1', 'MOU-BHA-OFT-2']];
    $header = ['branch_id' => $this->branch->id, 'purchase_date' => '2026-12-31'];
    $purchase = app(AssetPurchaseService::class)->createPurchase($header, [$item, $item], [], null);

    $codes = ['MOU-BHA-OFT-1', 'MOU-BHA-OFT-2', 'MOU-BHA-OFT-3', 'MOU-BHA-OFT-4'];
    expect(FixedAsset::query()->pluck('asset_tag')->all())->toBe($codes)
        ->and(FixedAsset::query()->pluck('manual_asset_code')->all())->toBe($codes);

    $line = $purchase->items->first();
    app(AssetPurchaseService::class)->updatePurchase($purchase, $header, [
        [...$item, 'id' => $line->id, 'manual_asset_codes' => ['MOU-BHA-OFT-1', 'MOU-BHA-OFT-30']],
        [...$item, 'id' => $purchase->items->last()->id, 'manual_asset_codes' => ['MOU-BHA-OFT-3', 'MOU-BHA-OFT-4']],
    ], [], null);
    expect(FixedAsset::query()->pluck('asset_tag')->all())->toBe(['MOU-BHA-OFT-1', 'MOU-BHA-OFT-30', 'MOU-BHA-OFT-3', 'MOU-BHA-OFT-4']);
});

test('the recode command converts old codes, supports dry run and can be rolled back', function () {
    ($this->asset)('MOU-BHA-OFT-9');
    $auto = ($this->asset)('FA-0004-2026-0001', '0004-FUR-00001');
    $custom = ($this->asset)('FA-0004-2026-0002', 'MY LABEL');
    $before = glob(storage_path('logs/fixed_asset_recode_*.csv'));

    $this->artisan('fixed-assets:recode-tags', ['--dry-run' => true])->assertSuccessful();
    expect($auto->refresh()->asset_tag)->toBe('FA-0004-2026-0001');

    $this->artisan('fixed-assets:recode-tags', ['--force' => true])->assertSuccessful();
    expect($auto->refresh()->only('asset_tag', 'manual_asset_code'))->toBe(['asset_tag' => 'MOU-BHA-OFT-10', 'manual_asset_code' => 'MOU-BHA-OFT-10'])
        ->and($custom->refresh()->only('asset_tag', 'manual_asset_code'))->toBe(['asset_tag' => 'MOU-BHA-OFT-11', 'manual_asset_code' => 'MY LABEL']);

    $file = array_values(array_diff(glob(storage_path('logs/fixed_asset_recode_*.csv')), $before))[0];
    $this->artisan('fixed-assets:recode-tags', ['--rollback' => $file])->assertSuccessful();
    unlink($file);
    expect($auto->refresh()->only('asset_tag', 'manual_asset_code'))->toBe(['asset_tag' => 'FA-0004-2026-0001', 'manual_asset_code' => '0004-FUR-00001']);
});

test('the deploy migration recodes old assets even with a stale config cache', function () {
    ($this->asset)('MOU-BHA-OFT-9');
    $old = ($this->asset)('FA-0004-2026-0004', '0004-FUR-00004');
    $before = glob(storage_path('logs/fixed_asset_recode_*.csv'));
    config(['fixed_asset_codes' => null]);

    $migration = require database_path('migrations/2026_12_31_110000_recode_fixed_asset_tags_to_register_format.php');
    $migration->up();
    $migration->up();

    array_map('unlink', array_diff(glob(storage_path('logs/fixed_asset_recode_*.csv')), $before));
    expect($old->refresh()->only('asset_tag', 'manual_asset_code'))->toBe(['asset_tag' => 'MOU-BHA-OFT-10', 'manual_asset_code' => 'MOU-BHA-OFT-10']);
});

test('conflicts are found across tag, manual code, padding and deleted assets', function () {
    $a = ($this->asset)('MOU-BHA-OFT-08', 'LABEL 5');
    ($this->asset)('MOU-BHA-OFT-20')->delete();

    expect($this->tags->conflictMessage('MOU-BHA-OFT-8'))->toContain('MOU-BHA-OFT-08', 'Bhabanipur')
        ->and($this->tags->conflictMessage($this->tags->normalize('label 5')))->not->toBeNull()
        ->and($this->tags->conflictMessage('MOU-BHA-OFT-20'))->toContain('deleted')
        ->and($this->tags->conflictMessage('MOU-BHA-OFT-8', $a->id))->toBeNull()
        ->and($this->tags->conflictMessage('MOU-BHA-OFT-80'))->toBeNull()
        ->and($this->tags->normalize(' mou-bha-mch-3 '))->toBe('MOU-BHA-MCh-3');
});

test('a purchase edit keeps codes with their asset and rejects a used one', function () {
    ($this->asset)('MOU-BHA-OFT-9');
    $item = ['asset_category_id' => $this->furniture->id, 'asset_sub_category_id' => $this->table->id, 'quantity' => 2, 'unit_purchase_amount' => 10];
    $header = ['branch_id' => $this->branch->id, 'purchase_date' => '2026-12-31'];
    $service = app(AssetPurchaseService::class);
    $purchase = $service->createPurchase($header, [$item], [], null);
    $item['id'] = $purchase->items->first()->id;

    $service->updatePurchase($purchase, $header, [[...$item, 'manual_asset_codes' => [null, 'room-7']]], [], null);
    expect(FixedAsset::query()->pluck('asset_tag')->all())->toBe(['MOU-BHA-OFT-9', 'MOU-BHA-OFT-10', 'ROOM-7']);

    expect(fn () => $service->updatePurchase($purchase, $header, [[...$item, 'manual_asset_codes' => ['MOU-BHA-OFT-09', 'ROOM-7']]], [], null))
        ->toThrow(ValidationException::class);
});
