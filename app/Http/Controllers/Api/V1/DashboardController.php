<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Account;
use App\Models\Ipo;
use App\Models\IpoApplication;
use App\Services\DashboardSummary;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $period = in_array($request->query('period'), array_keys(DashboardSummary::PERIODS), true) ? $request->query('period') : 'all';
        $summary = new DashboardSummary;
        [$from, $to] = DashboardSummary::periodRange($period);

        $accounts = Account::query()->mainAccounts()->where('is_active', true)->orderBy('name')->get()
            ->map(fn (Account $a) => ['id' => $a->id, 'name' => $a->name, 'type' => $a->type] + $summary->rollup($a->id))
            ->values();

        $count = fn (array $statuses) => IpoApplication::query()->whereIn('status', $statuses)
            ->selectRaw('COUNT(*) as n, COALESCE(SUM(amount), 0) as amount')->first();

        $waiting = $count(['applied']);
        $refund = $count(['not_allotted']);
        $toSell = IpoApplication::query()->where('status', 'allotted')->where('shares_allotted', '>', 0)->get()
            ->filter(fn (IpoApplication $a) => $a->shares_remaining > 0);

        $stale = IpoApplication::query()->where('status', 'applied')->where('applied_date', '<=', now()->subDays(10))->count();

        $openIpos = Ipo::query()->whereIn('status', ['open', 'upcoming'])->orderByUrgency()->limit(8)->get()
            ->map(fn (Ipo $i) => [
                'id' => $i->id, 'name' => $i->name, 'status' => $i->status, 'issue_type' => $i->issue_type,
                'open_date' => $i->open_date?->toDateString(), 'close_date' => $i->close_date?->toDateString(),
                'price_band' => $i->price_band, 'lot_amount' => $i->lot_amount, 'gmp' => $i->gmp !== null ? (float) $i->gmp : null,
            ]);

        return response()->json([
            'period' => $period,
            'periods' => DashboardSummary::PERIODS,
            'totals' => $summary->totals(),
            'hisab' => $summary->hisab(),
            'profit' => $summary->profit($from, $to),
            'profit_series' => $summary->profitSeries($period),
            'accounts' => $accounts,
            'attention' => [
                'waiting_result' => ['count' => (int) $waiting->n, 'amount' => (float) $waiting->amount],
                'refund_pending' => ['count' => (int) $refund->n, 'amount' => (float) $refund->amount],
                'to_sell' => ['count' => $toSell->count(), 'shares' => (int) $toSell->sum(fn ($a) => $a->shares_remaining)],
                'stale_applied' => $stale,
            ],
            'open_ipos' => $openIpos,
        ]);
    }
}
