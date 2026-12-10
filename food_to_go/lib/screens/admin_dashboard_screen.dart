import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_data.dart';

enum _AdminPage {
  dashboard('Dashboard', Icons.dashboard_outlined),
  reports('Reports', Icons.flag_outlined),
  concerns('Concerns', Icons.message_outlined),
  approvals('Approval Requests', Icons.fact_check_outlined);

  const _AdminPage(this.label, this.icon);

  final String label;
  final IconData icon;
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.appData,
    required this.onSignOut,
  });

  final AppData appData;
  final VoidCallback onSignOut;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  _AdminPage _page = _AdminPage.dashboard;
  late Future<Object> _content;
  List<PendingStallAccount> _requests = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _content = _load();
  }

  Future<Object> _load() async {
    final appData = widget.appData;
    switch (_page) {
      case _AdminPage.dashboard:
        final requests = await appData.loadPendingStallAccounts();
        if (mounted) setState(() => _requests = requests);
        return appData.loadFavoriteDashboard();
      case _AdminPage.approvals:
        final requests = await appData.loadPendingStallAccounts();
        if (mounted) setState(() => _requests = requests);
        return requests;
      case _AdminPage.reports:
        return appData.loadFeedback('Report');
      case _AdminPage.concerns:
        return appData.loadFeedback('Concern');
    }
  }

  void _showPage(_AdminPage page) {
    setState(() {
      _page = page;
      _content = _load();
    });
  }

  Future<void> _save(Future<void> Function() action, String success) async {
    if (_saving) return;
    setState(() => _saving = true);
    var message = success;
    try {
      await action();
    } catch (error) {
      message = 'Unable to save. $error';
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _content = _load();
        });
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _approve(PendingStallAccount account) => _save(
    () => widget.appData.approveRequestedStorefront(account),
    '${account.requestedName} was approved.',
  );

  Future<void> _decline(PendingStallAccount account) async {
    var reason = '';
    final submitted = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Decline request'),
          content: TextField(
            autofocus: true,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason shown to applicant',
            ),
            onChanged: (value) => setDialogState(() => reason = value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: reason.isEmpty
                  ? null
                  : () => Navigator.pop(context, reason),
              child: const Text('Decline request'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || submitted == null) return;
    await _save(
      () => widget.appData.declineStorefrontRequest(account.userId, submitted),
      'Request declined.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _page == _AdminPage.dashboard
              ? 'Administrator Dashboard'
              : _page.label,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _saving ? null : () => _showPage(_page),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              tileColor: Theme.of(context).colorScheme.primaryContainer,
              leading: const CircleAvatar(
                child: Icon(Icons.admin_panel_settings_outlined),
              ),
              title: const Text('Food to Go'),
              subtitle: const Text('Administrator'),
            ),
            for (final page in _AdminPage.values)
              ListTile(
                selected: page == _page,
                leading: Icon(page.icon),
                title: Text(page.label),
                trailing: page == _AdminPage.approvals && _requests.isNotEmpty
                    ? Badge(label: Text('${_requests.length}'))
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  _showPage(page);
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log Out'),
              onTap: widget.onSignOut,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_saving) const LinearProgressIndicator(),
          Expanded(
            child: FutureBuilder<Object>(
              future: _content,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final data = snapshot.data;
                final children = switch (data) {
                  Map<String, dynamic>() => _dashboard(data),
                  List<PendingStallAccount>() => _approvalCards(data),
                  List<Map<String, dynamic>>() => _feedbackCards(data),
                  _ => [
                    Text('Unable to load ${_page.label.toLowerCase()}.'),
                    if (snapshot.error case final PostgrestException error)
                      if (error.code == 'PGRST202')
                        const Text(
                          'The database needs the latest Food to Go upgrade.',
                        ),
                    TextButton(
                      onPressed: () => _showPage(_page),
                      child: const Text('Try again'),
                    ),
                  ],
                };
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: children,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _dashboard(Map<String, dynamic> data) {
    final foods = data['foods'] as List;
    final categories = data['categories'] as List;
    final bestSellers =
        [
          for (final stall in widget.appData.stalls)
            for (final food in stall.menu)
              if (food.orderCount > 0) (food: food, stall: stall),
        ]..sort((a, b) {
          final byOrders = b.food.orderCount.compareTo(a.food.orderCount);
          return byOrders != 0 ? byOrders : a.food.name.compareTo(b.food.name);
        });
    return [
      Card(
        child: ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: const Text('Review stall applications'),
          subtitle: Text('${_requests.length} awaiting review'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showPage(_AdminPage.approvals),
        ),
      ),
      const SizedBox(height: 16),
      _heading('Best Sellers'),
      if (bestSellers.isEmpty) const Text('No best sellers yet.'),
      for (final item in bestSellers.take(3))
        Card(
          child: ListTile(
            title: Text(item.food.name),
            subtitle: Text(item.stall.name),
            trailing: Text('${item.food.orderCount} ordered'),
          ),
        ),
      const SizedBox(height: 20),
      _heading('Favorites'),
      if (foods.isEmpty) const Text('No favorite foods yet.'),
      for (final food in foods)
        Card(
          child: ListTile(
            leading: const Icon(Icons.favorite_outline),
            title: Text(food['food_name'] as String),
            subtitle: Text(food['stall_name'] as String),
            trailing: Text('${food['saves']} saves'),
          ),
        ),
      const SizedBox(height: 20),
      Text(
        'Favorite category per stall',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (categories.isEmpty) const Text('No category results yet.'),
      for (final category in categories)
        Card(
          child: ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text(category['stall_name'] as String),
            subtitle: Text(category['category'] as String),
            trailing: Text('${category['saves']} saves'),
          ),
        ),
    ];
  }

  List<Widget> _approvalCards(List<PendingStallAccount> requests) => [
    _heading('Food Stall Account Approvals'),
    if (requests.isEmpty) const Text('No requests need your attention.'),
    for (final account in requests)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                account.requestedName ?? 'Waiting for a stall name',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(account.email),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(
                      account.needsReview ? 'Needs review' : 'Pending',
                    ),
                  ),
                  if (account.createdAt case final date?)
                    Text(
                      MaterialLocalizations.of(context).formatMediumDate(date),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (account.requestedName == null)
                const Text(
                  'The applicant can save their stall name on the Account Pending screen.',
                ),
              Wrap(
                spacing: 10,
                children: [
                  if (account.requestedName != null)
                    FilledButton(
                      onPressed: _saving ? null : () => _approve(account),
                      child: const Text('Approve'),
                    ),
                  OutlinedButton(
                    onPressed: _saving ? null : () => _decline(account),
                    child: const Text('Decline'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
  ];

  List<Widget> _feedbackCards(List<Map<String, dynamic>> entries) => [
    if (entries.isEmpty) Text('No ${_page.label.toLowerCase()} yet.'),
    for (final entry in entries)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry['subject'] as String,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(entry['description'] as String),
              const SizedBox(height: 8),
              Text(
                '${(entry['food_stalls'] as Map?)?['name'] ?? 'General'} · '
                '${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(entry['created_at'] as String).toLocal())}',
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(label: Text(entry['status'] as String)),
                  if (entry['status'] == 'New')
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => _updateFeedback(entry, 'Reviewed'),
                      child: const Text('Mark reviewed'),
                    ),
                  if (entry['status'] != 'Resolved')
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => _updateFeedback(entry, 'Resolved'),
                      child: const Text('Mark resolved'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
  ];

  Future<void> _updateFeedback(Map<String, dynamic> entry, String status) =>
      _save(
        () =>
            widget.appData.updateFeedbackStatus(entry['id'] as String, status),
        'Marked ${status.toLowerCase()}.',
      );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}
