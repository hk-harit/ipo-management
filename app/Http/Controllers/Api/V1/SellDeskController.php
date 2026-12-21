<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\IpoApplication;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/** After listing: send the sell request, then mark it sold. Same rules as the admin Sell Desk. */
class SellDeskController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $stage = in_array($request->query('stage'), ['request', 'waiting', 'sold'], true) ? $request->query('stage') : 'request';
        $all = $this->allotted($request->query('ipo_id'));

        $counts = [];
        foreach (['request', 'waiting', 'sold'] as $s) {
            $rows = $all->filter(fn ($a) => $this->stageOf($a) === $s);
            $counts[$s] = [
                'apps' => $rows->count(),
                'shares' => (int) $rows->sum(fn ($a) => $s === 'sold' ? (int) $a->shares_sold : $a->shares_remaining),
            ];
        }

        $groups = $all->filter(fn ($a) => $this->stageOf($a) === $stage)
            ->groupBy(fn ($a) => $this->accountOf($a))
            ->map(fn (Collection $apps, $accountId) => [
                'account_id' => (int) $accountId,
                'account' => ($apps->first()->sub_account_id ? $apps->first()->subAccount?->name : $apps->first()->account?->name) ?? 'Account #'.$accountId,
                'count' => $apps->count(),
                'shares' => (int) $apps->sum(fn ($a) => $stage === 'sold' ? (int) $a->shares_sold : $a->shares_remaining),
                'rows' => $apps->map(fn ($a) => [
                    'id' => $a->id,
                    'applicant' => $a->applicant?->name,
                    'pan' => $a->applicant?->pan_number,
                    'ipo' => $a->ipo?->name,
                    'shares' => $a->shares_allotted,
                    'shares_remaining' => $a->shares_remaining,
                    'shares_sold' => (int) $a->shares_sold,
                    'sell_requested_at' => $a->sell_requested_at?->toIso8601String(),
                    'net_received' => (float) $a->sales_net,
                ])->values(),
            ])->sortBy('account', SORT_NATURAL | SORT_FLAG_CASE)->values();

        return response()->json(['stage' => $stage, 'counts' => $counts, 'groups' => $groups]);
    }

    /** Sell request sent — for `ids`, or every application of `account_id`, or everything (`all`). */
    public function requestSell(Request $request): JsonResponse
    {
        $data = $request->validate(['ids' => ['nullable', 'array'], 'account_id' => ['nullable', 'integer'], 'all' => ['nullable', 'boolean'], 'ipo_id' => ['nullable', 'integer']]);
        $n = 0;

        foreach ($this->allotted($data['ipo_id'] ?? null)->filter(fn ($a) => $this->stageOf($a) === 'request') as $app) {
            if (in_array($app->id, $data['ids'] ?? [], true) || ($data['account_id'] ?? null) === $this->accountOf($app) || ! empty($data['all'])) {
                $app->update(['sell_requested_at' => now()]);
                $n++;
            }
        }

        return response()->json(['marked' => $n]);
    }

    public function undo(Request $request): JsonResponse
    {
        $data = $request->validate(['id' => ['required', 'integer']]);
        $app = $this->allotted(null)->firstWhere('id', $data['id']);

        if ($app && $this->stageOf($app) === 'waiting') {
            $app->update(['sell_requested_at' => null]);
        }

        return response()->json(['ok' => (bool) $app]);
    }

    /**
     * Sold — every remaining share of each application, at `price` (or its own price in
     * `prices[id]`), with `charges` per application.
     */
    public function sold(Request $request): JsonResponse
    {
        $data = $request->validate([
            'ids' => ['nullable', 'array'],
            'account_id' => ['nullable', 'integer'],
            'price' => ['nullable', 'numeric', 'min:0.01'],
            'prices' => ['nullable', 'array'],
            'charges' => ['nullable', 'numeric', 'min:0'],
            'sale_date' => ['nullable', 'date'],
            'ipo_id' => ['nullable', 'integer'],
        ]);

        $count = 0;
        $net = 0.0;

        DB::transaction(function () use ($data, &$count, &$net) {
            foreach ($this->allotted($data['ipo_id'] ?? null)->filter(fn ($a) => $this->stageOf($a) === 'waiting') as $app) {
                $picked = in_array($app->id, $data['ids'] ?? [], true) || (($data['account_id'] ?? null) === $this->accountOf($app));
                $price = (float) ($data['prices'][$app->id] ?? $data['price'] ?? 0);

                if (! $picked || $price <= 0 || $app->shares_remaining <= 0) {
                    continue;
                }

                $sale = $app->sales()->create([
                    'sale_date' => $data['sale_date'] ?? now()->toDateString(),
                    'shares_sold' => $app->shares_remaining,
                    'price_per_share' => $price,
                    'charges' => (float) ($data['charges'] ?? 0),
                ]);

                $count++;
                $net += (float) $sale->net_amount;
            }
        });

        return response()->json(['sold' => $count, 'net_credited' => $net]);
    }

    private function allotted(mixed $ipoId): Collection
    {
        return IpoApplication::query()
            ->whereIn('status', IpoApplication::ALLOTTED)->where('shares_allotted', '>', 0)
            ->with(['applicant:id,name,pan_number', 'ipo:id,name', 'account:id,name', 'subAccount:id,name', 'sales'])
            ->when($ipoId, fn ($q) => $q->where('ipo_id', (int) $ipoId))
            ->orderBy('applicant_id')->get();
    }

    private function stageOf(IpoApplication $a): string
    {
        if ($a->status === 'sold' || $a->shares_remaining === 0) {
            return 'sold';
        }

        return $a->sell_requested_at ? 'waiting' : 'request';
    }

    private function accountOf(IpoApplication $a): int
    {
        return (int) ($a->sub_account_id ?: $a->account_id);
    }
}
