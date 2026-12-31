<?php

use App\Models\AssetFinancialYear;
use App\Models\FixedAsset;
use App\Services\FixedAssetReportService;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    $columns = [
        'branches' => ['name', 'branch_code', 'deleted_at'],
        'asset_categories' => ['code', 'name'],
        'asset_sub_categories' => ['code', 'name'],
        'asset_financial_years' => ['label', 'start_date', 'end_date', 'is_active'],
        'asset_transfers' => ['fixed_asset_id', 'transfer_type', 'from_branch_id', 'to_branch_id', 'transfer_date'],
        'fixed_assets' => [...(new FixedAsset)->getFillable(), 'deleted_at'],
    ];
    foreach ($columns as $name => $fields) {
        Schema::create($name, function (Blueprint $table) use ($fields) {
            $table->id();
            foreach ($fields as $field) {
                str_ends_with($field, '_id') ? $table->unsignedBigInteger($field)->nullable() : $table->string($field)->nullable();
            }
            $table->timestamps();
        });
    }
    Schema::create('asset_depreciation_entries', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('fixed_asset_id');
        $table->integer('period_year');
        $table->integer('period_month');
        $table->decimal('depreciation_amount', 15, 2);
    });

    DB::table('branches')->insert(['id' => 1, 'name' => 'Atrai', 'branch_code' => '0002']);
    DB::table('asset_categories')->insert(['id' => 1, 'code' => 'FUR', 'name' => 'Furniture']);
    $this->fy = AssetFinancialYear::query()->forceCreate(['label' => '2026-27', 'start_date' => '2026-07-01', 'end_date' => '2027-06-30', 'is_active' => 1]);

    $this->addAssets = function (int $count) {
        for ($i = 0; $i < $count; $i++) {
            $id = DB::table('fixed_assets')->insertGetId([
                'asset_tag' => uniqid('T'), 'name' => 'x', 'branch_id' => 1, 'asset_category_id' => 1, 'status' => 'active',
                'purchase_date' => '2025-07-01', 'purchase_cost' => 1000, 'book_value' => 850, 'depreciation_rate' => 10,
            ]);
            DB::table('asset_depreciation_entries')->insert([
                ['fixed_asset_id' => $id, 'period_year' => 2026, 'period_month' => 6, 'depreciation_amount' => 100],
                ['fixed_asset_id' => $id, 'period_year' => 2026, 'period_month' => 7, 'depreciation_amount' => 30],
                ['fixed_asset_id' => $id, 'period_year' => 2027, 'period_month' => 1, 'depreciation_amount' => 20],
            ]);
            DB::table('asset_transfers')->insert(['fixed_asset_id' => $id, 'transfer_type' => 'branch', 'from_branch_id' => 9, 'to_branch_id' => 1, 'transfer_date' => '2026-08-01']);
        }
    };
    $this->run = function (string $slug): array {
        $config = config("fixed_asset_reports.reports.{$slug}");
        $filters = ['financial_year_id' => $this->fy->id, 'branch_id' => null, 'asset_category_id' => null, 'status' => null, 'date_from' => '2026-07-01', 'date_to' => '2027-06-30', 'year' => 2026, 'month' => 7];
        DB::flushQueryLog();
        DB::enableQueryLog();
        $payload = app(FixedAssetReportService::class)->build($slug, $config, $filters);

        return [$payload, count(DB::getQueryLog())];
    };
});

test('schedule reports use the same number of queries however many assets there are', function (string $slug) {
    ($this->addAssets)(2);
    [, $few] = ($this->run)($slug);
    ($this->addAssets)(20);
    [, $many] = ($this->run)($slug);

    expect($many)->toBe($few);
})->with(['category-wise-schedule', 'branch-wise-schedule', 'category-wise-schedule-2', 'branch-wise-schedule-2', 'category-wise-schedule-audit', 'branch-wise-schedule-audit']);

test('schedule amounts come from the posted entries of each period', function () {
    ($this->addAssets)(2);

    [$detail] = ($this->run)('category-wise-schedule');
    expect($detail['totals'])->toMatchArray(['opening_value' => 1800.0, 'depreciation_h1' => 60.0, 'depreciation_h2' => 40.0, 'closing_value' => 1700.0]);

    [$movement] = ($this->run)('category-wise-schedule-2');
    expect($movement['totals'])->toMatchArray(['depreciation' => 100.0, 'transfer_in' => 1700.0, 'transfer_out' => 0.0, 'cumulative_deduction' => 300.0]);

    [$audit] = ($this->run)('category-wise-schedule-audit');
    expect($audit['totals'])->toMatchArray(['dep_opening' => 200.0, 'dep_charged' => 100.0, 'dep_closing' => 300.0, 'written_down_value' => 1700.0]);
});

test('passed day is a whole number of calendar days', function () {
    ($this->addAssets)(1);

    $this->travelTo('2026-12-31 15:30:00');
    [$payload] = ($this->run)('category-wise-schedule-2');
    expect($payload['sections'][0]['rows'][0]['passed_day'])->toBe(548);

    $this->travelTo('2028-01-01 10:00:00');
    [$payload] = ($this->run)('category-wise-schedule-2');
    expect($payload['sections'][0]['rows'][0]['passed_day'])->toBe(729);
});
