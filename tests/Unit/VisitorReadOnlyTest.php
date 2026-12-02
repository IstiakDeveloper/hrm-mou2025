<?php

use App\Http\Middleware\BlockVisitorMutations;
use App\Models\Role;
use App\Models\User;
use Illuminate\Http\Request;

function makeHrmVisitorUser(): User
{
    $role = new Role([
        'name' => 'Visitor',
        'permissions' => [
            'employees.view',
            'branches.view',
            'roles.view',
            'reports.view',
            'reports.export',
            'admin.access',
        ],
        'block_payroll_module' => false,
    ]);
    $role->id = 9999;

    $user = new User([
        'name' => 'Visitor User',
        'email' => 'visitor@example.com',
        'role_id' => 9999,
    ]);
    $user->id = 9999;
    $user->setRelation('role', $role);
    $user->setRelation('roles', collect([$role]));

    return $user;
}

test('hrm visitor user has view permissions only', function () {
    $visitor = makeHrmVisitorUser();

    expect($visitor->isVisitor())->toBeTrue();
    expect($visitor->hasPermission('employees.view'))->toBeTrue();
    expect($visitor->hasPermission('reports.export'))->toBeTrue();
    expect($visitor->hasPermission('admin.access'))->toBeTrue();
    expect($visitor->hasPermission('employees.create'))->toBeFalse();
    expect($visitor->hasPermission('employees.edit'))->toBeFalse();
    expect($visitor->hasPermission('employees.delete'))->toBeFalse();
    expect($visitor->hasPermission('roles.edit'))->toBeFalse();
});

test('hrm BlockVisitorMutations allows GET and logout, and blocks POST/PUT/PATCH/DELETE', function () {
    $visitor = makeHrmVisitorUser();
    $middleware = new BlockVisitorMutations();
    $ok = static fn () => response('ok', 200);

    $getReq = Request::create('/employees', 'GET');
    $getReq->setUserResolver(static fn () => $visitor);
    expect($middleware->handle($getReq, $ok)->getStatusCode())->toBe(200);

    $logoutReq = Request::create('/logout', 'POST');
    $logoutReq->setUserResolver(static fn () => $visitor);
    expect($middleware->handle($logoutReq, $ok)->getStatusCode())->toBe(200);

    foreach (['POST', 'PUT', 'PATCH', 'DELETE'] as $method) {
        $jsonReq = Request::create('/employees', $method, [], [], [], ['HTTP_ACCEPT' => 'application/json']);
        $jsonReq->setUserResolver(static fn () => $visitor);
        expect($middleware->handle($jsonReq, $ok)->getStatusCode())->toBe(403);

        $webReq = Request::create('/employees', $method);
        $webReq->setUserResolver(static fn () => $visitor);
        $res = $middleware->handle($webReq, $ok);
        expect($res->isRedirect())->toBeTrue();
        expect($res->headers->get('Location'))->toContain('403');
    }
});
