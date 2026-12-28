<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Services\Mobile\WebActionGateway;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class GatewayController extends Controller
{
    public function __invoke(Request $request, WebActionGateway $gateway, string $path): Response
    {
        return $gateway->forward($request, $path);
    }
}
