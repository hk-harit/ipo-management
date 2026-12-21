import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'accounts_screen.dart';
import 'applicants_screen.dart';
import 'applications_screen.dart';
import 'khata_screen.dart';
import 'money_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    Widget item(IconData icon, String title, String sub, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            onTap: () => open(page),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.brand.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: AppColors.brand)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ])),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        Panel(
          child: Row(children: [
            CircleAvatar(radius: 24, backgroundColor: AppColors.brand, child: Text('${session.user?['name'] ?? 'A'}'.characters.first.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18))),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${session.user?['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('${session.user?['email'] ?? ''}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ])),
          ]),
        ),
        const SizedBox(height: 16),
        item(Icons.menu_book_rounded, 'Khata', 'Monthly income/expense and friends', const KhataScreen()),
        item(Icons.account_balance_outlined, 'Accounts', 'Balances and passbooks', const AccountsScreen()),
        item(Icons.swap_horiz_rounded, 'Money Desk', 'Expenses, udhar, salary, transfers', const MoneyScreen()),
        item(Icons.list_alt_rounded, 'All applications', 'Search by name or PAN', const ApplicationsScreen()),
        item(Icons.people_outline, 'Applicants', 'People you apply for', const ApplicantsScreen()),
        const SizedBox(height: 8),
        Panel(
          onTap: () async {
            if (await confirm(context, 'Sign out?', 'You will need to sign in again.', ok: 'Sign out')) {
              Lookups.clear();
              await session.signOut();
            }
          },
          padding: const EdgeInsets.all(14),
          child: const Row(children: [
            Icon(Icons.logout, color: AppColors.bad),
            SizedBox(width: 14),
            Text('Sign out', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.bad)),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text('Server: ${session.server}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5))),
      ]),
    );
  }
}
