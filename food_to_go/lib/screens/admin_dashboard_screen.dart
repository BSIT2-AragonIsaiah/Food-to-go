import 'package:flutter/material.dart';

import '../models/food_stall.dart';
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
        final (requests, stalls) = await (
          appData.loadPendingStallAccounts(),
          appData.loadAvailableStorefronts(),
        ).wait;
        if (mounted) setState(() => _requests = requests);
        return (requests, stalls);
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

  Future<void> _approve(
    PendingStallAccount account,
    List<FoodStall> stalls,
  ) async {
    final stallId = await showDialog<String>(
      context: context,
      builder: (_) => _ApprovalDialog(account: account, stalls: stalls),
    );
    if (!mounted || stallId == null) return;
    await _save(
      () => widget.appData.approveFoodStallAccount(
        userId: account.userId,
        stallId: stallId,
      ),
      '${account.email} was approved.',
    );
  }

  Future<void> _createAndApprove(PendingStallAccount account) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _ApprovalDialog(account: account),
    );
    if (!mounted || name == null) return;
    await _save(
      () => widget.appData.approveWithNewStorefront(account.userId, name),
      '$name was created and assigned to ${account.email}.',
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
            const DrawerHeader(child: Text('Food to Go Admin')),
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
                  (
                    List<PendingStallAccount> requests,
                    List<FoodStall> stalls,
                  ) =>
                    _approvalCards(requests, stalls),
                  List<Map<String, dynamic>>() => _feedbackCards(data),
                  _ => [
                    Text('Unable to load ${_page.label.toLowerCase()}.'),
                    if (snapshot.hasError) Text('${snapshot.error}'),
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
    return [
      Card(
        child: ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: const Text('Approval Requests'),
          subtitle: Text('${_requests.length} awaiting action'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showPage(_AdminPage.approvals),
        ),
      ),
      const SizedBox(height: 20),
      _heading('Top Three Favorites'),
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
      _heading('Favorite Category per Stall'),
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

  List<Widget> _approvalCards(
    List<PendingStallAccount> requests,
    List<FoodStall> stalls,
  ) => [
    _heading('Food Stall Account Approvals'),
    if (requests.isEmpty) const Text('No requests need your attention.'),
    if (requests.isNotEmpty && stalls.isEmpty)
      const Text(
        'All current storefronts are assigned. You can create one with a request.',
      ),
    for (final account in requests)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                account.email,
                style: Theme.of(context).textTheme.titleMedium,
              ),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (stalls.isNotEmpty)
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => _approve(account, stalls),
                      child: const Text('Assign storefront'),
                    ),
                  FilledButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _createAndApprove(account),
                    icon: const Icon(Icons.add_business_outlined),
                    label: const Text('Create storefront'),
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

class _ApprovalDialog extends StatefulWidget {
  const _ApprovalDialog({required this.account, this.stalls});

  final PendingStallAccount account;
  final List<FoodStall>? stalls;

  @override
  State<_ApprovalDialog> createState() => _ApprovalDialogState();
}

class _ApprovalDialogState extends State<_ApprovalDialog> {
  String? _value;

  @override
  Widget build(BuildContext context) {
    final stalls = widget.stalls;
    return AlertDialog(
      scrollable: true,
      title: Text(stalls == null ? 'Create storefront' : 'Assign storefront'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Approve ${widget.account.email} for this storefront.'),
            const SizedBox(height: 12),
            if (stalls == null)
              TextField(
                autofocus: true,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Storefront name'),
                onChanged: (value) => setState(() => _value = value.trim()),
              )
            else
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unassigned storefront',
                ),
                items: [
                  for (final stall in stalls)
                    DropdownMenuItem(
                      value: stall.id,
                      child: Text(stall.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => _value = value),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _value?.isNotEmpty == true
              ? () => Navigator.pop(context, _value)
              : null,
          child: const Text('Confirm approval'),
        ),
      ],
    );
  }
}
