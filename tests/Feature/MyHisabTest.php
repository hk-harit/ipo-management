<?php

namespace Tests\Feature;

use App\Filament\Widgets\MyHisabWidget;
use App\Models\Account;
use App\Models\Applicant;
use App\Models\Expense;
use App\Models\FundTransaction;
use App\Models\Ipo;
use App\Models\IpoApplication;
use App\Models\Source;
use App\Models\User;
use App\Services\DashboardSummary;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Livewire\Livewire;
use Tests\TestCase;

class MyHisabTest extends TestCase
{
    use RefreshDatabase;

    public function test_hisab_adds_up_what_sources_gave_what_i_have_and_the_difference(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']));

        $bank = Account::create(['name' => 'Bank', 'type' => 'bank', 'opening_balance' => 0]);
        $source = Source::create(['name' => 'Masa', 'profit_share_percent' => 50]);

        // The source handed in 100,000; 10,000 of it is now locked in an IPO; 5,000 was lent out.
        FundTransaction::create(['source_id' => $source->id, 'account_id' => $bank->id, 'type' => 'given', 'amount' => 100000, 'transaction_date' => now()]);
        IpoApplication::create([
            'ipo_id' => Ipo::create(['name' => 'IPO', 'status' => 'open'])->id,
            'applicant_id' => Applicant::create(['name' => 'A'])->id,
            'account_id' => $bank->id,
            'amount' => 10000,
            'applied_date' => now()->toDateString(),
            'status' => 'applied',
        ]);
        Expense::create(['type' => 'udhar_given', 'status' => 'pending', 'person_name' => 'X', 'amount' => 5000, 'account_id' => $bank->id, 'expense_date' => now()]);

        $h = (new DashboardSummary)->hisab();

        $this->assertSame(100000.0, $h['sources']);
        $this->assertSame(85000.0, $h['cash']);       // 100,000 − 10,000 in the IPO − 5,000 lent
        $this->assertSame(10000.0, $h['ipo']);
        $this->assertSame(5000.0, $h['udhar']);
        $this->assertSame(100000.0, $h['with_me']);
        $this->assertSame(-10000.0, $h['now_without_ipo']);   // bank 85,000 + udhar 5,000 − sources 100,000
        $this->assertSame(0.0, $h['after_ipo']);
    }

    public function test_the_hisab_widget_renders_in_plain_words(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']));

        Livewire::test(MyHisabWidget::class)
            ->assertSee('My Hisab')
            ->assertSee('Sources gave me')
            ->assertSee('Total with me');
    }
}
