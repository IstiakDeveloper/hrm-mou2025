<?php

use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    Schema::create('movement_penalties', function (Blueprint $table) {
        $table->id();
        $table->string('penalty_type')->default('movement_overdue');
        $table->string('status')->default('approved');
        $table->decimal('total_fine', 8, 2);
        $table->string('payment_method')->nullable()->default('cash');
        $table->string('sender_number')->nullable();
        $table->string('transaction_id')->nullable();
        $table->timestamp('payment_submitted_at')->nullable();
        $table->timestamp('approved_at')->nullable();
        $table->timestamp('created_at');
    });
    $this->commandOptions = ['--from' => '01/10/2026', '--to' => '11/10/2026', '--amount' => '40.50'];
    $this->penalties = DB::table('movement_penalties');
    $this->insert = fn ($amount, $date, $fields = []) => $this->penalties->insertGetId([
        'total_fine' => $amount, 'created_at' => $date, 'payment_submitted_at' => $date, ...$fields,
    ]);
});

it('keeps an exact combination of whole payments within inclusive Bangladesh dates', function () {
    $insert = $this->insert;
    $remove = $insert('30.00', '2026-10-01 00:00:00');
    $insert('20.25', '2026-10-11 23:59:59', ['payment_submitted_at' => '2026-11-01 09:00:00', 'payment_method' => null, 'sender_number' => 'example']);
    $insert('20.25', '2026-10-09 00:00:00', ['payment_submitted_at' => null, 'approved_at' => '2026-10-10 00:00:00', 'payment_method' => '', 'transaction_id' => 'legacy']);
    $insert('40.50', '2026-09-30 23:59:59', ['payment_submitted_at' => '2026-10-01 01:00:00']);
    $insert('40.50', '2026-10-12 00:00:00');
    $insert('40.50', '2026-10-01 00:00:00', ['status' => 'pending_verification']);
    $insert('40.50', '2026-10-01 00:00:00', ['payment_method' => null]);
    $insert('40.50', '2026-10-01 00:00:00', ['penalty_type' => 'attendance_absent']);
    $all = $this->penalties->orderBy('id')->pluck('id');

    $this->artisan('movement:reconcile-paid', $this->commandOptions + ['--dry-run' => true])
        ->expectsOutput('Would delete 1 record totalling BDT 30.00.')->assertSuccessful();
    expect($this->penalties->pluck('id')->all())->toBe($all->all());

    $this->artisan('movement:reconcile-paid', $this->commandOptions)->assertSuccessful();
    expect($this->penalties->pluck('id')->all())->toBe($all->reject(fn ($id) => $id === $remove)->values()->all());
    $this->artisan('movement:reconcile-paid', $this->commandOptions)
        ->expectsOutput('Deleted 0 records totalling BDT 0.00.')->assertSuccessful();
});

it('preserves all records when the requested total cannot be kept', function (string $amount) {
    ($this->insert)('20.00', '2026-10-05 09:00:00');
    ($this->insert)('40.00', '2026-10-05 10:00:00');
    $this->commandOptions['--amount'] = $amount;
    $this->artisan('movement:reconcile-paid', $this->commandOptions)->assertExitCode(1);
    expect($this->penalties->count())->toBe(2);
})->with(['30.00', '70.00']);

it('rejects invalid inputs before deletion', function (string $option, string $value) {
    ($this->insert)('40.50', '2026-10-01 00:00:00');
    $this->commandOptions[$option] = $value;
    $this->artisan('movement:reconcile-paid', $this->commandOptions)->assertExitCode(2);
    expect($this->penalties->count())->toBe(1);
})->with([['--from', '2026-10-01'], ['--from', '31/09/2026'], ['--to', '30/09/2026'], ['--amount', '-1'], ['--amount', '20.001']]);

it('accepts dates and a zero target interactively', function () {
    ($this->insert)('20.00', '2026-10-11 12:00:00');
    $this->artisan('movement:reconcile-paid')
        ->expectsQuestion('First penalty creation date (DD/MM/YYYY)', '11/10/2026')
        ->expectsQuestion('Last penalty creation date (DD/MM/YYYY)', '11/10/2026')
        ->expectsQuestion('Paid amount to keep (BDT)', '0')->assertSuccessful();
    expect($this->penalties->count())->toBe(0);
});
