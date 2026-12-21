<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Ipo;
use App\Models\IpoApplication;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class IpoController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filter = $request->query('filter', 'live');

        $query = Ipo::query()
            ->when($filter === 'live', fn ($q) => $q->live())
            ->when($filter === 'applied', fn ($q) => $q->whereIn('id', IpoApplication::query()->select('ipo_id')))
            ->when($filter === 'closed', fn ($q) => $q->whereNotIn('status', ['open', 'upcoming']))
            ->when($request->filled('q'), fn ($q) => $q->where('name', 'like', '%'.$request->query('q').'%'));

        $query = $filter === 'live' ? $query->orderByUrgency() : $query->orderByDesc('open_date');

        $ipos = $query->limit(100)->get();

        $apps = IpoApplication::query()->whereIn('ipo_id', $ipos->pluck('id'))
            ->selectRaw('ipo_id, COUNT(*) as n, SUM(amount) as amount')->groupBy('ipo_id')->get()->keyBy('ipo_id');

        return response()->json(['ipos' => $ipos->map(fn (Ipo $i) => $this->payload($i) + [
            'applications' => (int) ($apps[$i->id]->n ?? 0),
            'applied_amount' => (float) ($apps[$i->id]->amount ?? 0),
        ])->values()]);
    }

    public function show(Ipo $ipo): JsonResponse
    {
        $applications = IpoApplication::query()->where('ipo_id', $ipo->id)
            ->with(['applicant:id,name,pan_number', 'account:id,name', 'subAccount:id,name', 'source:id,name,profit_share_percent', 'sales'])
            ->orderBy('applicant_id')->orderBy('id')->get();

        $by = $applications->groupBy('status')->map(fn ($g) => ['count' => $g->count(), 'amount' => (float) $g->sum('amount')]);

        $sold = $applications->where('status', 'sold');

        return response()->json([
            'ipo' => $this->payload($ipo) + ['about' => $ipo->about, 'info_url' => $ipo->info_url, 'registrar' => $ipo->registrar],
            'summary' => [
                'applications' => $applications->count(),
                'applied' => (float) $applications->sum('amount'),
                'by_status' => $by,
                'profit' => (float) $sold->sum(fn ($a) => (float) $a->profit),
                'source_share' => (float) $sold->sum(fn ($a) => (float) $a->source_profit_share),
                'your_share' => (float) $sold->sum(fn ($a) => (float) $a->your_profit_share),
            ],
            'applications' => $applications->map(fn (IpoApplication $a) => ApplicationController::payload($a))->values(),
        ]);
    }

    /** Allotment Entry: set the result of many applications at once. */
    public function saveAllotment(Request $request, Ipo $ipo): JsonResponse
    {
        $data = $request->validate([
            'rows' => ['required', 'array', 'min:1'],
            'rows.*.id' => ['required', 'integer'],
            'rows.*.result' => ['required', 'in:allotted,not_allotted,pending'],
            'rows.*.shares' => ['nullable', 'integer', 'min:0'],
        ]);

        $apps = IpoApplication::query()->where('ipo_id', $ipo->id)
            ->whereIn('status', ['applied', 'allotted', 'not_allotted', 'refunded'])->get()->keyBy('id');

        $changed = ['allotted' => 0, 'not_allotted' => 0, 'pending' => 0];

        DB::transaction(function () use ($data, $apps, &$changed) {
            foreach ($data['rows'] as $row) {
                $app = $apps->get($row['id']);
                if (! $app) {
                    continue;
                }

                if ($row['result'] === 'allotted' && (int) ($row['shares'] ?? 0) <= 0) {
                    throw ValidationException::withMessages(['rows' => ($app->applicant?->name ?? 'Application').': enter the shares allotted']);
                }

                if ($this->currentResult($app) === $row['result']) {
                    continue;
                }

                $this->setResult($app, $row['result'], (int) ($row['shares'] ?? 0));
                $changed[$row['result']]++;
            }
        });

        return response()->json(['changed' => $changed]);
    }

    /**
     * Paste allotted PANs (optionally "PAN shares"); every other still-open application
     * of this IPO is marked not allotted when `mark_rest` is true.
     */
    public function pasteAllotment(Request $request, Ipo $ipo): JsonResponse
    {
        $data = $request->validate(['text' => ['required', 'string'], 'mark_rest' => ['nullable', 'boolean']]);

        preg_match_all(
            '/\b([A-Z]{5}[0-9]{4}[A-Z])\b(?:[\s,;:|\-]+(?:ALLOTTED|ALOTTED)?[\s,;:|\-]*(\d{1,6})(?![0-9A-Z]))?/',
            strtoupper($data['text']), $m, PREG_SET_ORDER,
        );

        $shares = [];
        foreach ($m as $x) {
            $shares[$x[1]] = isset($x[2]) && $x[2] !== '' ? (int) $x[2] : ($shares[$x[1]] ?? null);
        }

        if ($shares === []) {
            throw ValidationException::withMessages(['text' => 'No PAN found. Paste PANs like ABCDE1234F, one per line.']);
        }

        $apps = IpoApplication::query()->where('ipo_id', $ipo->id)
            ->whereIn('status', ['applied', 'allotted', 'not_allotted'])->with('applicant')->get();

        $lot = (int) $ipo->lot_size;
        $result = ['allotted' => 0, 'not_allotted' => 0, 'pans_not_found' => []];
        $seen = [];

        DB::transaction(function () use ($apps, $shares, $lot, $data, &$result, &$seen) {
            foreach ($apps as $app) {
                $pan = strtoupper((string) $app->applicant?->pan_number);

                if (array_key_exists($pan, $shares)) {
                    $seen[$pan] = true;
                    $this->setResult($app, 'allotted', $shares[$pan] ?? ($app->shares_allotted ?: $lot));
                    $result['allotted']++;
                } elseif (! empty($data['mark_rest']) && $app->status === 'applied') {
                    $this->setResult($app, 'not_allotted', 0);
                    $result['not_allotted']++;
                }
            }
        });

        $result['pans_not_found'] = array_values(array_diff(array_keys($shares), array_keys($seen)));

        return response()->json($result);
    }

    private function currentResult(IpoApplication $a): string
    {
        return match ($a->status) {
            'allotted' => 'allotted',
            'not_allotted', 'refunded' => 'not_allotted',
            default => 'pending',
        };
    }

    private function setResult(IpoApplication $app, string $result, int $shares): void
    {
        match ($result) {
            'allotted' => $app->update(['status' => 'allotted', 'shares_allotted' => $shares, 'return_amount' => null, 'return_date' => null]),
            'not_allotted' => $app->update(['status' => 'not_allotted', 'shares_allotted' => 0, 'return_amount' => null, 'return_date' => null]),
            default => $app->update(['status' => 'applied', 'shares_allotted' => null, 'return_amount' => null, 'return_date' => null]),
        };
    }

    private function payload(Ipo $i): array
    {
        return [
            'id' => $i->id,
            'name' => $i->name,
            'symbol' => $i->symbol,
            'issue_type' => $i->issue_type,
            'status' => $i->status,
            'open_date' => $i->open_date?->toDateString(),
            'close_date' => $i->close_date?->toDateString(),
            'allotment_date' => $i->allotment_date?->toDateString(),
            'listing_date' => $i->listing_date?->toDateString(),
            'price_band' => $i->price_band,
            'price_per_share' => $i->price_per_share !== null ? (float) $i->price_per_share : null,
            'lot_size' => $i->lot_size,
            'lot_amount' => $i->lot_amount,
            'gmp' => $i->gmp !== null ? (float) $i->gmp : null,
            'gmp_percent' => $i->gmp_percent !== null ? (float) $i->gmp_percent : null,
            'subscription_total' => $i->subscription_total !== null ? (float) $i->subscription_total : null,
            'subscription_retail' => $i->subscription_retail !== null ? (float) $i->subscription_retail : null,
            'logo_url' => $i->logo_url,
        ];
    }
}
