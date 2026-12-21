<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

/**
 * Token requests carry no session, but every model scopes itself to the signed-in
 * admin through the `web` guard (see App\Support\TenantContext). Hand the token's
 * user to that guard so the API sees exactly the books the admin panel sees.
 */
class ApiTenant
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        abort_unless($user instanceof User, 403, 'This login cannot use the app.');

        Auth::guard('web')->setUser($user);

        return $next($request);
    }
}
