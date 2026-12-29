<?php

namespace App\Http\Controllers\Auth;

use App\Http\Controllers\Controller;
use App\Services\Mobile\WebSessionLink;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

/** Opens the website for a person who is already signed in to the Windows app. */
class AppSessionController extends Controller
{
    public function __invoke(Request $request, WebSessionLink $links, string $code): Response
    {
        $grant = $links->redeem($code);
        if ($grant === null) {
            return response('This link has expired. Open the page again from Mousumi HRM.', 410)
                ->header('Content-Type', 'text/plain')
                ->header('Cache-Control', 'no-store');
        }

        $session = $request->session();
        $session->flush();
        Auth::guard('web')->login($grant['user']);
        $session->regenerate();
        $session->put([WebSessionLink::SESSION_TOKEN => $grant['token_id'], WebSessionLink::SESSION_EMBEDDED => $grant['embedded']]);
        if ($grant['user']->isBranchAccount()) {
            $session->put(['branch_login' => true, 'branch_context_id' => $grant['user']->branch_id]);
        }

        return redirect($grant['path'])->header('Referrer-Policy', 'no-referrer')->header('Cache-Control', 'no-store');
    }
}
