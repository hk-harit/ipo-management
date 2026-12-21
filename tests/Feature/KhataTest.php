<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class KhataTest extends TestCase
{
    use RefreshDatabase;

    public function test_personal_book_and_friend_book_keep_separate_balances(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => 'admin']));

        $dec = $this->postJson('/api/v1/khata', ['name' => 'December', 'kind' => 'personal'])->assertCreated()->json('book.id');
        $friend = $this->postJson('/api/v1/khata', ['name' => 'Rajesh', 'kind' => 'party'])->assertCreated()->json('book.id');

        $this->postJson("/api/v1/khata/$dec/entries", ['direction' => 'plus', 'amount' => 50000, 'note' => 'Salary'])->assertCreated();
        $this->postJson("/api/v1/khata/$dec/entries", ['direction' => 'minus', 'amount' => 1200, 'note' => 'Petrol'])->assertCreated();
        $this->postJson("/api/v1/khata/$friend/entries", ['direction' => 'plus', 'amount' => 5000, 'note' => 'Gave'])->assertCreated();
        $this->postJson("/api/v1/khata/$friend/entries", ['direction' => 'minus', 'amount' => 2000, 'note' => 'Got back'])->assertCreated();

        $list = $this->getJson('/api/v1/khata')->assertOk();
        $books = collect($list->json('books'))->keyBy('name');
        $this->assertSame(48800.0, (float) $books['December']['balance']);
        $this->assertSame(3000.0, (float) $books['Rajesh']['balance']);
        // Only friend books count towards "to get" – December is my own money.
        $this->assertSame(3000.0, (float) $list->json('to_get'));
        $this->assertSame(0.0, (float) $list->json('to_give'));

        $show = $this->getJson("/api/v1/khata/$friend")->assertOk();
        $this->assertSame(3000.0, (float) $show->json('entries.0.balance_after'));
    }

    public function test_a_book_is_private_to_its_owner_and_entries_can_be_removed(): void
    {
        $mine = User::factory()->create(['role' => 'admin']);
        $other = User::factory()->create(['role' => 'admin']);

        Sanctum::actingAs($mine);
        $id = $this->postJson('/api/v1/khata', ['name' => 'Mine', 'kind' => 'personal'])->json('book.id');
        $entry = $this->postJson("/api/v1/khata/$id/entries", ['direction' => 'plus', 'amount' => 100])->json('entry.id');

        Sanctum::actingAs($other);
        $this->getJson("/api/v1/khata/$id")->assertNotFound();
        $this->deleteJson("/api/v1/khata-entries/$entry")->assertNotFound();

        Sanctum::actingAs($mine);
        $this->deleteJson("/api/v1/khata-entries/$entry")->assertOk();
        $this->assertSame(0.0, (float) $this->getJson("/api/v1/khata/$id")->json('book.balance'));
        $this->deleteJson("/api/v1/khata/$id")->assertOk();
        $this->getJson('/api/v1/khata')->assertJsonCount(0, 'books');
    }

    public function test_amount_must_be_positive(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => 'admin']));
        $id = $this->postJson('/api/v1/khata', ['name' => 'X', 'kind' => 'party'])->json('book.id');
        $this->postJson("/api/v1/khata/$id/entries", ['direction' => 'plus', 'amount' => 0])->assertUnprocessable();
    }
}
