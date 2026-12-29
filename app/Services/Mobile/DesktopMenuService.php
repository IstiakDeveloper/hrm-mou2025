<?php

namespace App\Services\Mobile;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Routing\Route;
use Illuminate\Support\Facades\Route as Router;
use Throwable;

/**
 * Website pages the Windows app offers inside each module.
 *
 * Report names come from the report config files, so a new report shows up without a new
 * app version. Who may see a page is read from its own route, never repeated here.
 */
class DesktopMenuService
{
    /** Section => [config file, path prefix]. */
    private const CONFIG_REPORTS = [
        'human-resources' => [['hr_reports', '/hr/reports/']],
        'employee-loan' => [['employee_loan_reports', '/employee-loan/reports/']],
        'staff-fund' => [
            ['pf_reports', '/provident-fund/reports/'],
            ['gratuity_reports', '/gratuity/reports/'],
            ['staff_fund_reports', '/staff-fund/reports/'],
        ],
        'payroll' => [['payroll_reports', '/payroll/reports/']],
        'fixed-asset' => [['fixed_asset_reports', '/fixed-asset/reports/']],
    ];

    /** Reports that have a page of their own. */
    private const REPORTS = [
        'human-resources' => ['/employee/dashboard' => 'Employee Attendance, Movement & Leave Report'],
        'attendance-movement' => [
            '/attendance/daily-branch-summary' => 'Daily Branch Summary',
            '/attendance/monthly' => 'Monthly View',
            '/attendance/report' => 'Attendance Report',
            '/attendance/sheet-report' => 'Attendance Sheet Report',
            '/movements/report' => 'Movement Report',
        ],
        'leave' => [
            '/leave/applications/report' => 'Leave Report',
            '/reports/leave' => 'Leave Summary Report',
        ],
        'inventory' => [
            '/inventory/reports/stock-ledger' => 'Stock Ledger',
            '/inventory/reports/product-ledger' => 'Single Product Ledger',
        ],
        'administration' => ['/reports/administration' => 'Administration Summary'],
    ];

    /** Work that has no screen of its own in the app. */
    private const TOOLS = [
        'human-resources' => [
            '/employees' => 'Employee List with Import & Export',
            '/promotion-evaluations/create' => 'New Promotion Evaluation',
            '/confirmation-evaluations/create' => 'New Confirmation Evaluation',
            '/probation-increment-evaluations/create' => 'New Probation Increment Evaluation',
            '/trainee-evaluations/create' => 'New Trainee Evaluation',
            '/promotion-evaluations/templates' => 'Evaluation Templates',
            '/holidays/calendar' => 'Holiday Calendar',
        ],
        'employee-loan' => [
            '/employee-loans' => 'Loan Register with Schedule & Ledger',
            '/employee-loans/create' => 'New Direct Loan',
            '/loan-migration' => 'Loan Migration',
        ],
        'fixed-asset' => ['/fixed-assets/import' => 'Import Assets'],
    ];

    /** Pages whose controller lets in super admins only. */
    private const SUPER_ADMIN_ONLY = ['/promotion-evaluations/templates'];

    /** @return array<string, array{reports: list<array{title: string, path: string}>, tools: list<array{title: string, path: string}>}> */
    public function for(User $user): array
    {
        $menu = [];
        foreach (array_keys(self::REPORTS + self::CONFIG_REPORTS + self::TOOLS + ['documents' => 1]) as $section) {
            if (! $user->canAccessSection($section)) {
                continue;
            }
            $reports = $this->allowed($user, $this->reports($section));
            $tools = $this->allowed($user, self::TOOLS[$section] ?? []);
            $menu[$section] = ['reports' => $reports, 'tools' => $tools];
        }

        return $menu;
    }

    /** @return array<string, string> path => title */
    private function reports(string $section): array
    {
        $pages = self::REPORTS[$section] ?? [];
        foreach (self::CONFIG_REPORTS[$section] ?? [] as [$config, $prefix]) {
            foreach ((array) config($config.'.reports', []) as $slug => $report) {
                $pages[$prefix.$slug] = (string) ($report['title'] ?? $slug);
            }
        }

        return $pages;
    }

    /**
     * @param  array<string, string>  $pages
     * @return list<array{title: string, path: string}>
     */
    private function allowed(User $user, array $pages): array
    {
        $open = [];
        foreach ($pages as $path => $title) {
            if ($this->mayOpen($user, $path)) {
                $open[] = ['title' => $title, 'path' => $path];
            }
        }

        return $open;
    }

    private function mayOpen(User $user, string $path): bool
    {
        if (in_array($path, self::SUPER_ADMIN_ONLY, true) && ! $user->isSuperAdmin()) {
            return false;
        }
        // The employee list is closed to accounts staff by its controller.
        if ($path === '/employees' && $user->isAccountsDeskOnly()) {
            return false;
        }

        try {
            $route = Router::getRoutes()->match(Request::create($path));
        } catch (Throwable) {
            return false;
        }

        foreach ($this->permissions($route) as $anyOf) {
            if (! collect($anyOf)->contains(fn (string $permission) => $user->hasPermission($permission))) {
                return false;
            }
        }

        return true;
    }

    /** @return list<list<string>> Every group must be met by one of its permissions. */
    private function permissions(Route $route): array
    {
        $groups = [];
        foreach ($route->gatherMiddleware() as $middleware) {
            if (is_string($middleware) && preg_match('/(?:^|\\\\)(?:permission|CheckPermission):(.+)$/', $middleware, $match)) {
                $groups[] = array_values(array_filter(explode(',', $match[1])));
            }
        }

        return $groups;
    }
}
