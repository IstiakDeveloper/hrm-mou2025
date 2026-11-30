<?php

namespace App\Services;

use App\Models\Attendance;
use App\Models\AttendanceSetting;
use App\Models\Employee;
use App\Models\Holiday;
use App\Models\LeaveApplication;
use App\Models\Movement;
use App\Models\MovementPenalty;
use App\Models\User;
use App\Support\BangladeshDate;
use Carbon\Carbon;
use Illuminate\Support\Facades\Schema;

class AbsentPenaltySyncService
{
    public const ABSENT_FINE_AMOUNT = 30.00;

    /**
     * Create 30 Tk penalties for active employees marked absent on un-synced working days
     * (defaults to the last 7 days up to Bangladesh yesterday, bounded by absent_penalty_start_date if configured).
     * Because this runs after midnight, affected accounts are locked the very next day.
     */
    public function sync(?string $targetDate = null): int
    {
        if (! Schema::hasTable('movement_penalties') || ! Schema::hasColumn('movement_penalties', 'penalty_type')) {
            return 0;
        }

        $yesterday = BangladeshDate::now()->subDay()->startOfDay();

        if ($targetDate !== null) {
            $dates = [Carbon::parse($targetDate, BangladeshDate::TIMEZONE)->startOfDay()];
        } else {
            $lookbackStart = $yesterday->copy()->subDays(6);
            $configuredStart = config('attendance.absent_penalty_start_date');
            if ($configuredStart) {
                $minStart = Carbon::parse($configuredStart, BangladeshDate::TIMEZONE)->startOfDay();
                if ($minStart->gt($lookbackStart)) {
                    $lookbackStart = $minStart;
                }
            }

            $dates = [];
            for ($cursor = $lookbackStart->copy(); $cursor->lte($yesterday); $cursor->addDay()) {
                $dates[] = $cursor->copy();
            }
        }

        if ($dates === []) {
            return 0;
        }

        $startDate = $dates[0]->toDateString();
        $endDate = $dates[count($dates) - 1]->toDateString();

        $absentRows = Attendance::query()
            ->whereDate('date', '>=', $startDate)
            ->whereDate('date', '<=', $endDate)
            ->where('status', 'absent')
            ->whereNull('check_in')
            ->with('employee:id,status,current_branch_id')
            ->orderBy('date')
            ->get();

        if ($absentRows->isEmpty()) {
            return 0;
        }

        $count = 0;

        foreach ($absentRows as $attendance) {
            $employee = $attendance->employee;
            if (! $employee || $employee->status !== 'active') {
                continue;
            }

            $day = $attendance->date instanceof Carbon
                ? $attendance->date->copy()->startOfDay()
                : Carbon::parse($attendance->date, BangladeshDate::TIMEZONE)->startOfDay();
            $date = $day->toDateString();

            if ($this->shouldSkip($employee, $day, $date)) {
                continue;
            }

            $alreadyExists = MovementPenalty::query()
                ->where('employee_id', $employee->id)
                ->where('penalty_type', MovementPenalty::TYPE_ATTENDANCE_ABSENT)
                ->whereDate('absent_date', $date)
                ->exists();

            if ($alreadyExists) {
                continue;
            }

            $userId = User::query()->where('employee_id', $employee->id)->value('id');

            MovementPenalty::create([
                'penalty_type' => MovementPenalty::TYPE_ATTENDANCE_ABSENT,
                'movement_id' => null,
                'attendance_id' => $attendance->id,
                'absent_date' => $date,
                'employee_id' => $employee->id,
                'user_id' => $userId,
                'overdue_days' => 1,
                'fine_per_day' => self::ABSENT_FINE_AMOUNT,
                'total_fine' => self::ABSENT_FINE_AMOUNT,
                'status' => 'unpaid',
                'resolution_status' => 'pending',
            ]);

            $count++;
        }

        return $count;
    }

    private function shouldSkip(Employee $employee, Carbon $day, string $date): bool
    {
        if (AttendanceSetting::isWeekendForEmployee($day, (int) $employee->id)) {
            return true;
        }

        if ($this->isHoliday($employee, $date, $day)) {
            return true;
        }

        if (LeaveApplication::query()
            ->where('employee_id', $employee->id)
            ->where('status', 'approved')
            ->whereDate('start_date', '<=', $date)
            ->whereDate('end_date', '>=', $date)
            ->exists()) {
            return true;
        }

        if (Movement::query()
            ->where('employee_id', $employee->id)
            ->coveringAttendanceDate($date)
            ->exists()) {
            return true;
        }

        return false;
    }

    private function isHoliday(Employee $employee, string $date, Carbon $day): bool
    {
        $branchId = $employee->current_branch_id;

        return Holiday::query()
            ->where(function ($query) use ($date, $day) {
                $query->whereDate('date', $date)
                    ->orWhere(function ($recurring) use ($day) {
                        $recurring->where('is_recurring', true)
                            ->whereMonth('date', $day->month)
                            ->whereDay('date', $day->day);
                    });
            })
            ->where(function ($query) use ($branchId) {
                if ($branchId) {
                    $query->whereJsonContains('applicable_branches', (string) $branchId)
                        ->orWhereNull('applicable_branches')
                        ->orWhereJsonLength('applicable_branches', 0);
                } else {
                    $query->whereNull('applicable_branches')
                        ->orWhereJsonLength('applicable_branches', 0);
                }
            })
            ->exists();
    }
}
