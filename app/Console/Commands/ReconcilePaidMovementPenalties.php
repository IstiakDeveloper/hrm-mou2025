<?php

namespace App\Console\Commands;

use App\Models\MovementPenalty;
use App\Support\BangladeshDate;
use Carbon\CarbonImmutable;
use DomainException;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;

class ReconcilePaidMovementPenalties extends Command
{
    // Set these to reuse the same inputs, or enter them when running the command.
    private const FROM_DATE = null;   // DD/MM/YYYY

    private const TO_DATE = null;     // DD/MM/YYYY, inclusive

    private const KEEP_AMOUNT = null; // Taka, e.g. '1620.00'

    protected $signature = 'movement:reconcile-paid
                            {--from= : First payment date (DD/MM/YYYY)}
                            {--to= : Last payment date (DD/MM/YYYY)}
                            {--amount= : Total paid amount to keep in taka}
                            {--dry-run : Preview the records that would be deleted}';

    protected $description = 'Keep an exact total of paid movement penalties and delete the excess records in the payment date range';

    public function handle(): int
    {
        $inputs = [
            'from' => $this->option('from') ?? self::FROM_DATE,
            'to' => $this->option('to') ?? self::TO_DATE,
            'amount' => $this->option('amount') ?? self::KEEP_AMOUNT,
        ];
        $questions = ['from' => 'First payment date (DD/MM/YYYY)', 'to' => 'Last payment date (DD/MM/YYYY)', 'amount' => 'Paid amount to keep (BDT)'];
        foreach ($questions as $key => $question) {
            if ($inputs[$key] === null && $this->input->isInteractive()) {
                $inputs[$key] = $this->ask($question);
            }
        }

        $dateRule = 'date_format:'.BangladeshDate::DISPLAY_FORMAT;
        $validation = Validator::make($inputs, [
            'from' => ['required', $dateRule],
            'to' => ['required', $dateRule, 'after_or_equal:from'],
            'amount' => ['required', 'regex:/\A[0-9]{1,15}(?:\.[0-9]{1,2})?\z/'],
        ], ['amount.regex' => 'Enter a non-negative taka amount with up to two decimal places.']);
        if ($validation->fails()) {
            $this->error(implode(PHP_EOL, $validation->errors()->all()));

            return self::INVALID;
        }

        $from = CarbonImmutable::createFromFormat('!'.BangladeshDate::DISPLAY_FORMAT, $inputs['from'], BangladeshDate::TIMEZONE);
        $until = CarbonImmutable::createFromFormat('!'.BangladeshDate::DISPLAY_FORMAT, $inputs['to'], BangladeshDate::TIMEZONE)->addDay();
        $target = $this->toPaisa($inputs['amount']);
        $preview = (bool) $this->option('dry-run');

        try {
            [$total, $count, $removedIds] = DB::transaction(function () use ($from, $until, $target, $preview) {
                // Older payments can predate the payment submission timestamp column.
                $paidDate = 'COALESCE(payment_submitted_at, approved_at)';
                $query = MovementPenalty::query()->paid()
                    ->where('penalty_type', MovementPenalty::TYPE_MOVEMENT_OVERDUE)
                    ->whereRaw("$paidDate >= ? AND $paidDate < ?", [$from, $until])
                    ->orderByRaw($paidDate)->orderBy('id');
                $records = ($preview ? $query : $query->lockForUpdate())->get();
                $amounts = [];
                foreach ($records as $record) {
                    if (str_starts_with($record->total_fine, '-')) {
                        throw new DomainException("Penalty #{$record->id} has a negative fine.");
                    }
                    $amounts[$record->id] = $this->toPaisa($record->total_fine);
                }

                $total = array_sum($amounts);
                if ($target > $total) {
                    throw new DomainException('The amount to keep exceeds the paid total of BDT '.number_format($total / 100, 2).'.');
                }
                $keep = $target === $total ? $amounts : $this->exactSelection($amounts, $target);
                $removed = array_diff_key(array_filter($amounts), $keep);
                if (! $preview) {
                    foreach ($records as $record) {
                        if (isset($removed[$record->id]) && ! $record->delete()) {
                            throw new DomainException("Could not delete penalty #{$record->id}.");
                        }
                    }
                }

                return [$total, count($amounts), array_keys($removed)];
            }, 3);
        } catch (DomainException $error) {
            $this->error($error->getMessage());

            return self::FAILURE;
        }

        $this->info(sprintf('%s to %s | Paid BDT %s (%d records) | Keep BDT %s (%d records)',
            $inputs['from'], $inputs['to'], number_format($total / 100, 2), $count,
            number_format($target / 100, 2), $count - count($removedIds)));
        $this->line(sprintf('%s %d %s totalling BDT %s.', $preview ? 'Would delete' : 'Deleted',
            count($removedIds), Str::plural('record', count($removedIds)), number_format(($total - $target) / 100, 2)));
        if ($removedIds !== []) {
            $this->line('Penalty IDs: '.implode(', ', $removedIds));
        }

        return self::SUCCESS;
    }

    private function toPaisa(string $amount): int
    {
        [$taka, $paisa] = array_pad(explode('.', $amount, 2), 2, '');

        return (int) $taka * 100 + (int) str_pad($paisa, 2, '0');
    }

    /** Find whole records in payment date order. Each reachable sum remembers its last record. */
    private function exactSelection(array $amounts, int $target): array
    {
        $keep = [];
        $remaining = $target;
        foreach ($amounts as $id => $amount) {
            if ($amount <= $remaining) {
                $keep[$id] = true;
                $remaining -= $amount;
            }
        }
        if ($remaining === 0) {
            return $keep;
        }

        // A large early payment can prevent a greedy match even when a combination exists.
        $lastRecord = [0 => 0];
        foreach ($amounts as $id => $amount) {
            foreach ($lastRecord as $sum => $_) {
                $next = $sum + $amount;
                if ($next <= $target && ! isset($lastRecord[$next])) {
                    $lastRecord[$next] = $id;
                }
            }
            if (isset($lastRecord[$target])) {
                $keep = [];
                for ($sum = $target; $sum > 0; $sum -= $amounts[$id]) {
                    $id = $lastRecord[$sum];
                    $keep[$id] = true;
                }

                return $keep;
            }
        }

        throw new DomainException('No combination of whole paid penalties matches the requested amount.');
    }
}
