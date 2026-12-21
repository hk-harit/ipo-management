<?php

namespace App\Filament\Widgets;

use App\Services\DashboardSummary;
use Filament\Widgets\Widget;

/**
 * The first thing on the dashboard, in plain words: what the sources gave me,
 * what I have now, what is locked in IPOs, and whether I am up or down.
 */
class MyHisabWidget extends Widget
{
    protected static ?int $sort = 0;

    protected int|string|array $columnSpan = 'full';

    protected static string $view = 'filament.widgets.my-hisab';

    /** @return array<string, float> */
    public function getHisab(): array
    {
        return (new DashboardSummary)->hisab();
    }
}
