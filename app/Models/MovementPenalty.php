<?php

namespace App\Models;

use App\Support\MovementFineGate;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class MovementPenalty extends Model
{
    use HasFactory;

    public const TYPE_MOVEMENT_OVERDUE = 'movement_overdue';

    public const TYPE_ATTENDANCE_ABSENT = 'attendance_absent';

    protected $fillable = [
        'penalty_type',
        'movement_id',
        'attendance_id',
        'absent_date',
        'employee_id',
        'user_id',
        'overdue_days',
        'fine_per_day',
        'total_fine',
        'payment_method',
        'sender_number',
        'transaction_id',
        'payment_submitted_at',
        'status',
        'resolution_status',
        'resolution_type',
        'resolved_at',
        'resolution_notes',
        'admin_remarks',
        'approved_by',
        'approved_at',
    ];

    protected $casts = [
        'absent_date' => 'date',
        'overdue_days' => 'integer',
        'fine_per_day' => 'decimal:2',
        'total_fine' => 'decimal:2',
        'payment_submitted_at' => 'datetime',
        'approved_at' => 'datetime',
        'resolved_at' => 'datetime',
    ];

    protected static function booted(): void
    {
        $forget = static function (MovementPenalty $penalty): void {
            MovementFineGate::forget($penalty->user_id ? (int) $penalty->user_id : null);

            if ($penalty->employee_id) {
                $loginId = User::query()->where('employee_id', $penalty->employee_id)->value('id');
                MovementFineGate::forget($loginId ? (int) $loginId : null);
            }
        };

        static::saved($forget);
        static::deleted($forget);
    }

    public function movement()
    {
        return $this->belongsTo(Movement::class);
    }

    public function attendance()
    {
        return $this->belongsTo(Attendance::class);
    }

    public function employee()
    {
        return $this->belongsTo(Employee::class);
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function approver()
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function isUnpaid(): bool
    {
        return $this->status === 'unpaid';
    }

    public function isPending(): bool
    {
        return $this->status === 'pending_verification';
    }

    public function isApproved(): bool
    {
        return $this->status === 'approved';
    }

    public function scopeCreatedInDateRange(Builder $query, ?string $from, ?string $to): Builder
    {
        if ($from) {
            $query->whereDate('created_at', '>=', $from);
        }
        if ($to) {
            $query->whereDate('created_at', '<=', $to);
        }

        return $query;
    }

    public function scopePaid(Builder $query): Builder
    {
        return $query->where('status', 'approved')->where(function (Builder $payment) {
            $payment->where('sender_number', '!=', '')
                ->orWhere('transaction_id', '!=', '')
                ->orWhere('payment_method', '!=', '');
        });
    }

    /**
     * Resolve any post-unlock pending absent penalties covered by a newly submitted leave or movement.
     */
    public static function resolvePendingForDateRange(
        int $employeeId,
        string $fromDate,
        string $toDate,
        string $resolutionType,
        ?string $notes = null,
    ): int {
        if (! \Illuminate\Support\Facades\Schema::hasTable('movement_penalties')
            || ! \Illuminate\Support\Facades\Schema::hasColumn('movement_penalties', 'resolution_status')) {
            return 0;
        }

        $penalties = self::query()
            ->where('employee_id', $employeeId)
            ->where('penalty_type', self::TYPE_ATTENDANCE_ABSENT)
            ->where('status', 'approved')
            ->where('resolution_status', 'pending')
            ->whereDate('absent_date', '>=', $fromDate)
            ->whereDate('absent_date', '<=', $toDate)
            ->get();

        foreach ($penalties as $penalty) {
            $penalty->update([
                'resolution_status' => 'resolved',
                'resolution_type' => $resolutionType,
                'resolved_at' => now(),
                'resolution_notes' => $notes,
            ]);
        }

        return $penalties->count();
    }
}
