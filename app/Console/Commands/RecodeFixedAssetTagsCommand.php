<?php

namespace App\Console\Commands;

use App\Models\FixedAsset;
use App\Services\FixedAssetTagService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use RuntimeException;

class RecodeFixedAssetTagsCommand extends Command
{
    protected $signature = 'fixed-assets:recode-tags
                            {--dry-run : Show the new codes only, do not write}
                            {--rollback= : Restore the old codes from a CSV this command wrote}
                            {--force : Skip confirmation}';

    protected $description = 'Convert FA-0004-2026-0001 style asset codes to the register format (MOU-BHA-OFT-10)';

    public function handle(FixedAssetTagService $tags): int
    {
        if ($this->option('rollback')) {
            return $this->rollback((string) $this->option('rollback'));
        }

        $dryRun = (bool) $this->option('dry-run');
        if (! $dryRun && ! $this->option('force') && ! $this->confirm('Change all FA- asset codes to the MOU- format?')) {
            return self::SUCCESS;
        }

        $changes = [];
        DB::beginTransaction();
        try {
            $assets = FixedAsset::query()
                ->with(['branch' => fn ($q) => $q->withTrashed(), 'category', 'subCategory'])
                ->where('asset_tag', 'like', 'FA-%')
                ->orderBy('id')
                ->lockForUpdate()
                ->get();

            foreach ($assets as $asset) {
                $oldTag = $asset->asset_tag;
                $oldManual = $asset->manual_asset_code;
                $code = $tags->next($asset->branch, $asset->category, $asset->subCategory);

                // A code someone typed by hand stays; only blank and auto generated ones change.
                $autoManual = $oldManual === null || preg_match('/^[A-Z0-9]+-[A-Z0-9]+-\d{5}$/i', $oldManual) === 1;
                $newManual = $autoManual ? $code : $oldManual;

                DB::table('fixed_assets')->where('id', $asset->id)->update([
                    'asset_tag' => $code,
                    'manual_asset_code' => $newManual,
                ]);
                $changes[] = [$asset->id, $oldTag, $oldManual, $code, $newManual, $asset->branch->name, $asset->name];
            }

            if ($changes !== [] && ! $dryRun) {
                $path = storage_path('logs/fixed_asset_recode_'.now()->format('Ymd_His').'.csv');
                $this->writeCsv($path, $changes);
                $this->info("Old and new codes saved to: {$path}");
            }

            $dryRun ? DB::rollBack() : DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();
            throw $e;
        }

        $this->table(['ID', 'Old tag', 'Old code', 'New tag', 'New code', 'Branch', 'Asset'], $changes);
        $this->info(count($changes).' asset(s) '.($dryRun ? 'would change (dry run, nothing written).' : 'changed.'));

        return self::SUCCESS;
    }

    private function rollback(string $path): int
    {
        if (! is_readable($path)) {
            $this->error("File not readable: {$path}");

            return self::FAILURE;
        }

        $handle = fopen($path, 'r');
        fgetcsv($handle, escape: '');
        $restored = 0;
        $skipped = 0;
        DB::transaction(function () use ($handle, &$restored, &$skipped) {
            while (($row = fgetcsv($handle, escape: '')) !== false) {
                [$id, $oldTag, $oldManual, $newTag] = $row;
                $updated = DB::table('fixed_assets')->where('id', $id)->where('asset_tag', $newTag)->update([
                    'asset_tag' => $oldTag,
                    'manual_asset_code' => $oldManual === '' ? null : $oldManual,
                ]);
                $updated ? $restored++ : $skipped++;
            }
        });
        fclose($handle);
        $this->info("{$restored} asset(s) restored, {$skipped} skipped.");

        return self::SUCCESS;
    }

    /**
     * @param  list<array<int, mixed>>  $changes
     */
    private function writeCsv(string $path, array $changes): void
    {
        $handle = fopen($path, 'w');
        if ($handle === false) {
            throw new RuntimeException("Cannot write {$path}; no codes were changed.");
        }
        fputcsv($handle, ['id', 'old_tag', 'old_code', 'new_tag', 'new_code', 'branch', 'name'], escape: '');
        foreach ($changes as $change) {
            fputcsv($handle, $change, escape: '');
        }
        fclose($handle);
    }
}
