<?php

namespace App\Models;

use App\Services\LogBookPaymentWorkflowService;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class MovementLogBookPayment extends Model
{
    protected $fillable = [
        'voucher_no',
        'employee_id',
        'period_year',
        'period_month',
        'total_official_km',
        'km_limit',
        'billed_official_km',
        'rate_per_km',
        'total_amount',
        'entry_count',
        'approval_scope',
        'submitter_tier',
        'needs_recommendation',
        'status',
        'processed_by',
        'processed_at',
        'recommended_by',
        'recommended_at',
        'recommendation_remarks',
        'approved_by',
        'approved_at',
        'approval_remarks',
    ];

    protected $casts = [
        'total_official_km' => 'decimal:2',
        'km_limit' => 'decimal:2',
        'billed_official_km' => 'decimal:2',
        'rate_per_km' => 'decimal:2',
        'total_amount' => 'decimal:2',
        'processed_at' => 'datetime',
        'recommended_at' => 'datetime',
        'approved_at' => 'datetime',
    ];

    protected function needsRecommendation(): Attribute
    {
        // Include existing Head Office payments and retain their recommendation on the voucher,
        // while allowing direct-to-ED tiers (and legacy Head Office Department Head rows) to skip recommendation.
        return Attribute::get(function ($value): bool {
            $directToEdTiers = [
                LogBookPaymentWorkflowService::TIER_DEPARTMENT_HEAD,
                LogBookPaymentWorkflowService::TIER_ASSISTANT_DIRECTOR,
                LogBookPaymentWorkflowService::TIER_DIRECTOR,
                LogBookPaymentWorkflowService::TIER_EXECUTIVE_DIRECTOR,
            ];

            if (in_array((string) $this->submitter_tier, $directToEdTiers, true)) {
                return false;
            }

            if ($this->isHeadOfficeScope() && $this->status === 'pending' && $this->recommended_at === null) {
                $employee = $this->employee;
                if ($employee && app(LogBookPaymentWorkflowService::class)->isDepartmentHead($employee)) {
                    return false;
                }
            }

            if ((bool) $value) {
                return true;
            }

            return $this->isHeadOfficeScope()
                && (in_array($this->status, ['pending', 'recommended'], true) || $this->recommended_at !== null);
        });
    }

    public function employee(): BelongsTo
    {
        return $this->belongsTo(Employee::class);
    }

    public function logBooks(): HasMany
    {
        return $this->hasMany(MovementLogBook::class, 'log_book_payment_id');
    }

    public function processor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'processed_by');
    }

    public function recommender(): BelongsTo
    {
        return $this->belongsTo(User::class, 'recommended_by');
    }

    public function approver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function periodLabel(): string
    {
        return sprintf('%04d-%02d', $this->period_year, $this->period_month);
    }

    public function isPending(): bool
    {
        return $this->status === 'pending';
    }

    public function isHeadOfficeScope(): bool
    {
        return $this->approval_scope === 'head_office';
    }
}
