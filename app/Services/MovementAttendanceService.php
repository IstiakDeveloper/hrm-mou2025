<?php

namespace App\Services;

use App\Models\Attendance;
use App\Models\AttendanceSetting;
use App\Models\Employee;
use App\Models\Movement;
use Illuminate\Support\Facades\DB;

class MovementAttendanceService
{
    /** Recalculate the union of the old and new employee/dates, including on reassignment. */
    public function sync(?Movement $before, ?Movement $after): void
    {
        $days = [];
        foreach ([$before, $after] as $movement) {
            if (! $movement?->auto_attendance_enabled || $movement->movement_type !== 'official') {
                continue;
            }
            foreach ($movement->dates as $date) {
                $days[$movement->employee_id][$date] = true;
            }
        }
        if ($days === []) {
            return;
        }
        ksort($days);
        DB::transaction(function () use ($days) {
            foreach ($days as $employeeId => $dates) {
                Employee::whereKey($employeeId)->lockForUpdate()->firstOrFail(['id']);
                ksort($dates);
                foreach (array_keys($dates) as $date) {
                    $this->syncDay($employeeId, $date);
                }
            }
        });
    }

    private function syncDay(int $employeeId, string $date): void
    {
        $row = Attendance::where('employee_id', $employeeId)->whereDate('date', $date)->lockForUpdate()->first();
        $movements = Movement::where('employee_id', $employeeId)->where('auto_attendance_enabled', true)
            ->coveringAttendanceDate($date)->orderBy('from_datetime')->orderBy('id')->get();
        if ($movements->isEmpty() || AttendanceSetting::isWeekendForEmployee($date, $employeeId)) {
            if ($row && $row->attendance_before_movement !== null) {
                $base = $row->attendance_before_movement;
                if ($base['movement_id'] && ! Movement::whereKey($base['movement_id'])->exists()) {
                    $base['movement_id'] = null;
                }
                foreach (['check_in', 'check_out', 'status', 'remarks', 'movement_id'] as $field) {
                    $row->{$field} = $base[$field];
                }
                $row->attendance_before_movement = null;
                $row->save();
            }

            return;
        }

        $row ??= new Attendance(['employee_id' => $employeeId, 'date' => $date]);
        $base = $row->attendance_before_movement ?? [
            'check_in' => $row->check_in?->format('H:i:s'),
            'check_out' => $row->check_out?->format('H:i:s'),
            'had_check_in' => (bool) $row->check_in,
            'status' => $row->status ?? 'absent',
            'remarks' => $row->remarks,
            'movement_id' => $row->movement_id,
        ];
        $in = $base['check_in'];
        $out = $base['check_out'];
        $remarks = [$base['remarks']];
        foreach ($movements as $movement) {
            $remarks[] = 'On official movement: '.$movement->purpose;
            $returned = $movement->actual_return_datetime;
            if ($returned && $returned->toDateString() === $date) {
                $remarks[] = 'Movement completed: '.$returned->toDateTimeString();
            }
            if ($movement->is_multi_day) {
                continue;
            }
            $start = $movement->from_datetime->format('H:i:s');
            if (! $base['had_check_in'] && ($in === null || $start < $in)) {
                $in = $start;
            }
            if ($returned && $returned->toDateString() === $date) {
                $out = max($out, $returned->format('H:i:s'));
            }
        }
        if (isset($base['last_device_punch']) && $in !== null && $base['last_device_punch'] > $in) {
            $out = max($out, $base['last_device_punch']);
        }
        $row->attendance_before_movement = $base;
        $row->check_in = $in;
        $row->check_out = $out;
        $row->status = $base['status'] === 'absent' ? 'on_duty' : $base['status'];
        $row->movement_id = $movements->last()->id;
        $row->remarks = implode(' | ', array_unique(array_filter($remarks)));
        $row->savingMovementAttendance = true;
        $row->save();
    }
}
