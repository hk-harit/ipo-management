<?php

namespace App\Models;

use App\Models\Concerns\BelongsToUser;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * A khata (ledger), kept completely apart from IPO accounts.
 *
 * kind = personal: my own income/expense book (e.g. "December"). plus = income, minus = expense.
 * kind = party: a friend I gave money to. plus = I gave (will get back), minus = I got back / I owe.
 *
 * In both: balance = plus - minus. Green (>0) = money in / to get, red (<0) = expense / to give.
 */
class KhataBook extends Model
{
    use BelongsToUser;

    public const PERSONAL = 'personal';

    public const PARTY = 'party';

    protected $fillable = ['user_id', 'name', 'kind', 'phone', 'notes'];

    public function entries(): HasMany
    {
        return $this->hasMany(KhataEntry::class);
    }

    /** @return array{plus: float, minus: float, balance: float} */
    public function totals(): array
    {
        $plus = (float) $this->entries()->where('direction', 'plus')->sum('amount');
        $minus = (float) $this->entries()->where('direction', 'minus')->sum('amount');

        return ['plus' => round($plus, 2), 'minus' => round($minus, 2), 'balance' => round($plus - $minus, 2)];
    }
}
