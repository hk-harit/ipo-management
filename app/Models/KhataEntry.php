<?php

namespace App\Models;

use App\Models\Concerns\BelongsToUser;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class KhataEntry extends Model
{
    use BelongsToUser;

    protected $fillable = ['user_id', 'khata_book_id', 'direction', 'amount', 'entry_date', 'note'];

    protected function casts(): array
    {
        return ['amount' => 'decimal:2', 'entry_date' => 'date'];
    }

    public function book(): BelongsTo
    {
        return $this->belongsTo(KhataBook::class, 'khata_book_id');
    }
}
