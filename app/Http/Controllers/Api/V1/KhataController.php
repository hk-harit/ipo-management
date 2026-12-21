<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\KhataBook;
use App\Models\KhataEntry;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class KhataController extends Controller
{
    public function index(): JsonResponse
    {
        $books = KhataBook::query()
            ->withSum(['entries as plus_sum' => fn ($q) => $q->where('direction', 'plus')], 'amount')
            ->withSum(['entries as minus_sum' => fn ($q) => $q->where('direction', 'minus')], 'amount')
            ->orderBy('name')->get()
            ->map(fn (KhataBook $b) => $this->bookPayload($b, (float) $b->plus_sum, (float) $b->minus_sum));

        $parties = $books->where('kind', KhataBook::PARTY);

        return response()->json([
            'books' => $books->values(),
            'to_get' => round($parties->where('balance', '>', 0)->sum('balance'), 2),
            'to_give' => round(abs($parties->where('balance', '<', 0)->sum('balance')), 2),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $book = KhataBook::create($this->validated($request));

        return response()->json(['book' => $this->bookPayload($book, 0, 0)], 201);
    }

    public function update(Request $request, KhataBook $book): JsonResponse
    {
        $book->update($this->validated($request, update: true));
        $t = $book->totals();

        return response()->json(['book' => $this->bookPayload($book, $t['plus'], $t['minus'])]);
    }

    public function destroy(KhataBook $book): JsonResponse
    {
        $book->delete();

        return response()->json(['ok' => true]);
    }

    public function show(KhataBook $book): JsonResponse
    {
        $t = $book->totals();
        $rows = $book->entries()->orderByDesc('entry_date')->orderByDesc('id')->get();

        // Running balance after each entry (oldest first), shown newest first.
        $running = 0.0;
        $balances = [];
        foreach ($rows->reverse() as $e) {
            $running += $e->direction === 'plus' ? (float) $e->amount : -(float) $e->amount;
            $balances[$e->id] = round($running, 2);
        }

        return response()->json([
            'book' => $this->bookPayload($book, $t['plus'], $t['minus']),
            'entries' => $rows->map(fn (KhataEntry $e) => $this->entryPayload($e) + ['balance_after' => $balances[$e->id]])->values(),
        ]);
    }

    public function storeEntry(Request $request, KhataBook $book): JsonResponse
    {
        $entry = $book->entries()->create($this->validatedEntry($request));

        return response()->json(['entry' => $this->entryPayload($entry)], 201);
    }

    public function updateEntry(Request $request, KhataEntry $entry): JsonResponse
    {
        $entry->update($this->validatedEntry($request));

        return response()->json(['entry' => $this->entryPayload($entry->refresh())]);
    }

    public function destroyEntry(KhataEntry $entry): JsonResponse
    {
        $entry->delete();

        return response()->json(['ok' => true]);
    }

    private function validated(Request $request, bool $update = false): array
    {
        return $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'kind' => [$update ? 'sometimes' : 'required', Rule::in([KhataBook::PERSONAL, KhataBook::PARTY])],
            'phone' => ['nullable', 'string', 'max:30'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);
    }

    private function validatedEntry(Request $request): array
    {
        $data = $request->validate([
            'direction' => ['required', Rule::in(['plus', 'minus'])],
            'amount' => ['required', 'numeric', 'gt:0', 'max:999999999'],
            'entry_date' => ['nullable', 'date'],
            'note' => ['nullable', 'string', 'max:255'],
        ]);
        $data['entry_date'] ??= now()->toDateString();

        return $data;
    }

    private function bookPayload(KhataBook $b, float $plus, float $minus): array
    {
        return [
            'id' => $b->id, 'name' => $b->name, 'kind' => $b->kind, 'phone' => $b->phone, 'notes' => $b->notes,
            'plus' => round($plus, 2), 'minus' => round($minus, 2), 'balance' => round($plus - $minus, 2),
        ];
    }

    private function entryPayload(KhataEntry $e): array
    {
        return [
            'id' => $e->id, 'direction' => $e->direction, 'amount' => (float) $e->amount,
            'date' => $e->entry_date?->toDateString(), 'note' => $e->note,
        ];
    }
}
