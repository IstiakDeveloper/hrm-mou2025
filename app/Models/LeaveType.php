<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class LeaveType extends Model
{
    use HasFactory;

    protected $fillable = [
        'name',
        'days_allowed',
        'is_paid',
        'description',
        'carry_forward',
    ];

    protected $casts = [
        'is_paid' => 'boolean',
        'carry_forward' => 'boolean',
    ];

    public function appliesToGender(?string $gender): bool
    {
        $name = strtolower(trim((string) $this->name));
        $gender = strtolower(trim((string) $gender));

        if (str_contains($name, 'maternity')) {
            return in_array($gender, ['female', 'f'], true);
        }
        if (str_contains($name, 'paternity')) {
            return in_array($gender, ['male', 'm'], true);
        }

        return true;
    }

    public function leaveBalances()
    {
        return $this->hasMany(LeaveBalance::class);
    }

    public function leaveApplications()
    {
        return $this->hasMany(LeaveApplication::class);
    }
}
