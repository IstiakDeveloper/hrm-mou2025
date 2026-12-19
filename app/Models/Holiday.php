<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Holiday extends Model
{
    use HasFactory;

    protected $fillable = [
        'title',
        'date',
        'description',
        'is_recurring',
        'applicable_branches',
    ];

    protected $casts = [
        'date' => 'date:Y-m-d',  // Ensure proper date format
        'is_recurring' => 'boolean',
        'applicable_branches' => 'array',
    ];

    public function appliesToBranch($branchId)
    {
        $branches = $this->applicable_branches;

        // If empty array or null, applies to all branches
        if (empty($branches)) {
            return true;
        }

        // Check if branch ID is in the applicable branches array (int or string)
        return in_array((int) $branchId, array_map('intval', $branches), true);
    }

    public function scopeOnDate($query, Carbon|string $date)
    {
        $day = $date instanceof Carbon ? $date : Carbon::parse($date);
        $dateStr = $day->toDateString();

        return $query->where(function ($q) use ($dateStr, $day) {
            $q->whereDate('date', $dateStr)
                ->orWhere(function ($recurring) use ($day) {
                    $recurring->where('is_recurring', true)
                        ->whereMonth('date', $day->month)
                        ->whereDay('date', $day->day);
                });
        });
    }

    public function scopeForBranch($query, $branchId)
    {
        if ($branchId === null || $branchId === '') {
            return $query->where(function ($q) {
                $q->whereNull('applicable_branches')
                    ->orWhereJsonLength('applicable_branches', 0);
            });
        }

        $branchInt = (int) $branchId;
        $branchStr = (string) $branchId;

        return $query->where(function ($q) use ($branchInt, $branchStr) {
            // Match both integer and string representations in JSON_CONTAINS
            $q->whereJsonContains('applicable_branches', $branchInt)
                ->orWhereJsonContains('applicable_branches', $branchStr)
                ->orWhereJsonLength('applicable_branches', 0)
                ->orWhereNull('applicable_branches');
        });
    }

    public static function isHolidayForEmployee(Employee $employee, Carbon|string $date): bool
    {
        return static::query()
            ->onDate($date)
            ->forBranch($employee->current_branch_id)
            ->exists();
    }
}
