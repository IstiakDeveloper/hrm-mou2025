<?php

namespace App\Http\Middleware;

use App\Support\EvaluationVisibility;
use Closure;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Applies the appraisal list's limit when one appraisal is opened directly by its id. */
class EnsureEvaluationVisible
{
    public function handle(Request $request, Closure $next): Response
    {
        $evaluation = $request->route('evaluation');

        if ($evaluation instanceof Model && ! EvaluationVisibility::canSee($request->user(), $evaluation)) {
            return redirect()->route('error.403', ['reason' => 'out_of_scope']);
        }

        return $next($request);
    }
}
