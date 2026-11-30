<?php

namespace App\Models;

use App\Services\MovementAttendancePolicy;
use App\Services\MovementAttendanceService;
use App\Support\InertiaShellCache;
use Carbon\Carbon;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Movement extends Model
{
    use HasFactory;

    protected $fillable = [
        'employee_id',
        'movement_type',
        'is_multi_day',
        'from_datetime',
        'to_datetime',
        'purpose',
        'destination',
        'remarks',
        'work_result',
        'start_meter_reading',
        'start_place',
        'status',
        'is_returned',
        'actual_return_datetime',
    ];

    protected $casts = [
        'auto_attendance_enabled' => 'boolean',
        'is_multi_day' => 'boolean',
        'from_datetime' => 'datetime',
        'to_datetime' => 'datetime',
        'actual_return_datetime' => 'datetime',
        'is_returned' => 'boolean',
        'start_meter_reading' => 'decimal:2',
    ];

    protected static function booted(): void
    {
        $forget = static function (Movement $movement): void {
            InertiaShellCache::forgetForEmployee($movement->employee_id ? (int) $movement->employee_id : null);
        };

        static::saving(function (Movement $movement) {
            // Serialize the snapshot and attendance updates with settings changes and device punches.
            $employeeIds = array_filter([$movement->getRawOriginal('employee_id'), $movement->employee_id]);
            Employee::whereKey($employeeIds)->orderBy('id')->lockForUpdate()->get(['id']);
            if (! $movement->exists || ($movement->auto_attendance_enabled !== null && $movement->isDirty('employee_id'))) {
                $movement->auto_attendance_enabled = MovementAttendancePolicy::enabledFor((int) $movement->employee_id);
            } elseif ($movement->auto_attendance_enabled === null
                && $movement->movement_type === 'official'
                && $movement->isDirty(['status', 'employee_id'])
                && in_array($movement->getRawOriginal('status'), ['pending', 'approved', 'active'], true)
                && ! $movement->allowsAttendanceWrites()) {
                // An open legacy visit must not become eligible again during a later sync.
                $movement->auto_attendance_enabled = false;
            }
        });
        static::saved(function (Movement $movement) {
            if ($movement->wasRecentlyCreated && $movement->employee_id && $movement->from_datetime) {
                $fromYmd = $movement->from_datetime->toDateString();
                $toYmd = ($movement->is_multi_day && $movement->to_datetime)
                    ? $movement->to_datetime->toDateString()
                    : $fromYmd;

                MovementPenalty::resolvePendingForDateRange(
                    (int) $movement->employee_id,
                    $fromYmd,
                    $toYmd,
                    'movement',
                    "Movement #{$movement->id} submitted"
                );
            }

            if (! $movement->wasRecentlyCreated && ! $movement->wasChanged([
                'employee_id', 'movement_type', 'status', 'is_multi_day', 'purpose',
                'from_datetime', 'to_datetime', 'actual_return_datetime',
            ])) {
                return;
            }
            $previous = $movement->getRawOriginal();
            $before = isset($previous['id']) ? (new static)->newFromBuilder($previous) : null;
            app(MovementAttendanceService::class)->sync($before, $movement);
        });
        static::deleted(fn (Movement $movement) => app(MovementAttendanceService::class)->sync($movement, null));
        static::saved($forget);
        static::deleted($forget);
    }

    public function employee()
    {
        return $this->belongsTo(Employee::class);
    }

    public function logBook()
    {
        return $this->hasOne(MovementLogBook::class);
    }

    // অ্যাটেন্ডেন্স রেকর্ডগুলির সাথে রিলেশন
    public function attendances()
    {
        return $this->hasMany(Attendance::class);
    }

    public function penalties()
    {
        return $this->hasMany(MovementPenalty::class);
    }

    public function latestPenalty()
    {
        return $this->hasOne(MovementPenalty::class)->latestOfMany();
    }

    // মুভমেন্ট সম্পূর্ণ হয়েছে কিনা চেক করা
    public function isCompleted()
    {
        return $this->status === 'completed';
    }

    // মুভমেন্ট অ্যাক্টিভ আছে কিনা
    public function isActive()
    {
        return $this->status === 'active';
    }

    // ফেরার সময় সেট করা হয়েছে কিনা
    public function hasReturnTime()
    {
        return $this->actual_return_datetime !== null;
    }

    // মুভমেন্টের সময়কাল গণনা করা (ঘন্টায়)
    public function getDurationInHoursAttribute()
    {
        $startTime = $this->from_datetime;
        $endTime = $this->actual_return_datetime ?? $this->to_datetime;

        return $startTime->diffInHours($endTime);
    }

    // প্ল্যান করা সময়ের চেয়ে বেশি নেওয়া হয়েছে কিনা
    public function isOverdue()
    {
        if (! $this->actual_return_datetime) {
            return false;
        }

        return $this->actual_return_datetime->gt($this->to_datetime);
    }

    // সময়কাল যাচাই - কতক্ষণ আগে/পরে ফিরেছে
    public function getTimeDifferenceAttribute()
    {
        if (! $this->actual_return_datetime) {
            return null;
        }

        $diffMinutes = $this->to_datetime->diffInMinutes($this->actual_return_datetime, false);

        if ($diffMinutes > 0) {
            return $diffMinutes.' minutes later than planned';
        } elseif ($diffMinutes < 0) {
            return abs($diffMinutes).' minutes earlier than planned';
        } else {
            return 'exactly on time';
        }
    }

    /**
     * Calendar dates this movement may affect attendance.
     * Single-day returns start date; multi-day returns date range from start to end.
     */
    public function getDatesAttribute()
    {
        if (! $this->is_multi_day || ! $this->to_datetime) {
            return [$this->from_datetime->copy()->format('Y-m-d')];
        }

        $dates = [];
        $current = $this->from_datetime->copy()->startOfDay();
        $end = $this->to_datetime->copy()->startOfDay();

        while ($current->lte($end)) {
            $dates[] = $current->format('Y-m-d');
            $current->addDay();
        }

        return $dates;
    }

    public function scopeEligibleForAttendance($query)
    {
        return $query->where(fn ($q) => $q->whereNull('auto_attendance_enabled')->orWhere('auto_attendance_enabled', true));
    }

    /** New visits have a fixed decision. Legacy visits need the employee rule before writing a punch. */
    public function allowsAttendanceWrites(): bool
    {
        return $this->movement_type === 'official'
            && ($this->auto_attendance_enabled ?? MovementAttendancePolicy::enabledFor((int) $this->employee_id));
    }

    public function scopeCoveringAttendanceDate($query, string $ymd)
    {
        return $query->overlappingAttendancePeriod($ymd, $ymd);
    }

    public function scopeOverlappingAttendancePeriod($query, string $from, string $to)
    {
        return $query->eligibleForAttendance()
            ->where('movement_type', 'official')
            ->where(fn ($q) => $q->whereIn('status', ['active', 'completed'])
                ->orWhere(fn ($approved) => $approved->where('auto_attendance_enabled', true)->where('status', 'approved')))
            ->whereDate('from_datetime', '<=', $to)
            ->where(fn ($q) => $q->whereDate('from_datetime', '>=', $from)
                ->orWhere(fn ($multi) => $multi->where('is_multi_day', true)->whereDate('to_datetime', '>=', $from)
                    ->where(fn ($end) => $end->whereNull('auto_attendance_enabled')
                        ->orWhereNull('actual_return_datetime')->orWhereDate('actual_return_datetime', '>=', $from))));
    }

    public function scopeForAttendanceReportPeriod($query, string $from, string $to)
    {
        // Older reports selected legacy movements by start date only.
        return $query->overlappingAttendancePeriod($from, $to)
            ->where(fn ($q) => $q->whereNotNull('auto_attendance_enabled')->orWhereDate('from_datetime', '>=', $from));
    }

    /**
     * Whether this movement covers attendance for the given calendar date.
     */
    public function coversAttendanceDate(Carbon|string $date): bool
    {
        if ($this->auto_attendance_enabled === false || $this->movement_type !== 'official') {
            return false;
        }

        if (! in_array($this->status, ['active', 'completed'], true) && ! ($this->auto_attendance_enabled && $this->status === 'approved')) {
            return false;
        }

        $ymd = $date instanceof Carbon ? $date->toDateString() : Carbon::parse($date)->toDateString();
        $fromYmd = $this->from_datetime->toDateString();

        if ($this->is_multi_day) {
            $toYmd = $this->to_datetime ? $this->to_datetime->toDateString() : $fromYmd;

            if ($this->auto_attendance_enabled && $this->actual_return_datetime) {
                $toYmd = min($toYmd, $this->actual_return_datetime->toDateString());
            }

            return $ymd >= $fromYmd && $ymd <= $toYmd;
        }

        return $fromYmd === $ymd;
    }

    // পূর্বের অনুমোদন সম্পর্কিত মেথড গুলি সাপোর্ট হিসেবে রাখা হয়েছে
    // (যদি আপনার ডাটাবেসে পুরনো মুভমেন্ট থাকে)

    public function approver()
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function isApproved()
    {
        return $this->status === 'completed' || $this->status === 'approved';
    }

    public function approvedBy()
    {
        return $this->belongsTo(User::class, 'approved_by');
    }
}
