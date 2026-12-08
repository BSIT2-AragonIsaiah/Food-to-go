
import 'package:flutter/material.dart';

import '../models/food_stall.dart';
import '../services/app_data.dart';

enum AdminSection {
  dashboard,
  reports,
  concerns,
  approvalRequests,
  topFavoriteFoods,
  favoriteCategoryPerStall,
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
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends State<AdminDashboardScreen> {
  AdminSection _section = AdminSection.dashboard;

  List<PendingStallAccount> _accounts = [];
  final Map<String, String?> _selectedStalls = {};
  List<FoodStall> _availableStalls = [];

  bool _approving = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final accounts =
          await widget.appData.loadPendingStallAccounts();

      final availableIds =
          await widget.appData.loadAvailableStorefrontIds();

      if (!mounted) return;

      setState(() {
        _accounts = accounts;

        _availableStalls = widget.appData.stalls
            .where((stall) => availableIds.contains(stall.id))
            .toList();

        _selectedStalls.removeWhere(
          (userId, stallId) =>
              !availableIds.contains(stallId) ||
              !accounts.any(
                (account) => account.userId == userId,
              ),
        );
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _approve(PendingStallAccount account) async {
    final stallId = _selectedStalls[account.userId];

    if (stallId == null) {
      setState(() {
        _error = 'Select a storefront first.';
      });
      return;
    }

    setState(() {
      _approving = true;
      _error = null;
    });

    try {
      await widget.appData.approveFoodStallAccount(
        userId: account.userId,
        stallId: stallId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${account.email} was approved.'),
        ),
      );

      await _loadAccounts();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Unable to approve account: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _approving = false);
      }
    }
  }

  String get _title {
    switch (_section) {
      case AdminSection.dashboard:
        return 'Administrator Dashboard';
      case AdminSection.reports:
        return 'Reports';
      case AdminSection.concerns:
        return 'Concerns';
      case AdminSection.approvalRequests:
        return 'Approval Requests';
      case AdminSection.topFavoriteFoods:
        return 'Top 3 Favorite Foods';
      case AdminSection.favoriteCategoryPerStall:
        return 'Favorite Category per Stall';
    }
  }

  void _selectSection(AdminSection section) {
    setState(() => _section = section);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _approving
                ? null
                : _loadAccounts,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      // ADMINISTRATOR SIDE DRAWER
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      child: Icon(Icons.admin_panel_settings),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Food to Go',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text('Administrator'),
                  ],
                ),
              ),

              _drawerItem(
                icon: Icons.dashboard_outlined,
                title: 'Dashboard',
                section: AdminSection.dashboard,
              ),

              _drawerItem(
                icon: Icons.flag_outlined,
                title: 'Reports',
                section: AdminSection.reports,
              ),

              _drawerItem(
                icon: Icons.message_outlined,
                title: 'Concerns',
                section: AdminSection.concerns,
              ),

              _drawerItem(
                icon: Icons.fact_check_outlined,
                title: 'Approval Requests',
                section: AdminSection.approvalRequests,
              ),

              const Divider(),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ANALYTICS',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),

              _drawerItem(
                icon: Icons.leaderboard_outlined,
                title: 'Top 3 Favorite Foods',
                section: AdminSection.topFavoriteFoods,
              ),

              _drawerItem(
                icon: Icons.category_outlined,
                title: 'Favorite Category per Stall',
                section: AdminSection.favoriteCategoryPerStall,
              ),

              const Spacer(),
              const Divider(),

              ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: Colors.red,
                ),
                title: const Text('Log out'),
                onTap: widget.onSignOut,
              ),
            ],
          ),
        ),
      ),

      body: _buildSelectedPage(),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String title,
    required AdminSection section,
  }) {
    return ListTile(
      selected: _section == section,
      leading: Icon(icon),
      title: Text(title),
      onTap: () => _selectSection(section),
    );
  }

  Widget _buildSelectedPage() {
    switch (_section) {
      case AdminSection.dashboard:
        return _buildDashboard();

      case AdminSection.reports:
        return _buildBackendNotice(
          'Reports',
          'Reports submitted by Regular Users will appear here '
              'when the shared report service is connected.',
          Icons.flag_outlined,
        );

      case AdminSection.concerns:
        return _buildBackendNotice(
          'Concerns',
          'Questions and complaints submitted by Regular Users '
              'will appear here when the shared concern service '
              'is connected.',
          Icons.message_outlined,
        );

      case AdminSection.approvalRequests:
        return _buildApprovalRequests();

      case AdminSection.topFavoriteFoods:
        return _buildAnalyticsPage(
          'Top 3 Favorite Foods',
          'Cross-user favorite totals require an administrator aggregation service. The current favorites list is restricted to the signed-in user.',
          Icons.leaderboard_outlined,
        );

      case AdminSection.favoriteCategoryPerStall:
        return _buildAnalyticsPage(
          'Favorite Category per Stall',
          'The current FoodItem model does not contain a category field. This feature needs category data before it can calculate accurate results.',
          Icons.category_outlined,
        );
    }
  }

  Widget _buildDashboard() {
    final regularCount = 0;
    final stallCount = 0;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Welcome, Administrator!',
          style: Theme.of(context).textTheme.headlineSmall,
        ),

        const SizedBox(height: 6),

        const Text(
          'Manage Food to Go and monitor its activities.',
        ),

        const SizedBox(height: 22),

        Card(
          child: ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Regular Users'),
            subtitle: const Text(
              'Account activity is not currently aggregated.',
            ),
            trailing: Text('$regularCount'),
          ),
        ),

        Card(
          child: ListTile(
            leading: const Icon(Icons.store_outlined),
            title: const Text('Food Stall / Staff'),
            subtitle: const Text(
              'Account activity is not currently aggregated.',
            ),
            trailing: Text('$stallCount'),
          ),
        ),

        const SizedBox(height: 20),

        FilledButton.icon(
          onPressed: () {
            setState(
              () => _section = AdminSection.approvalRequests,
            );
          },
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Manage Approval Requests'),
        ),
      ],
    );
  }

  Widget _buildAnalyticsPage(
    String title,
    String message,
    IconData icon,
  ) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            Icon(icon, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _analyticsNotice(message),
      ],
    );
  }

  Widget _analyticsNotice(String message) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  Widget _buildBackendNotice(
    String title,
    String message,
    IconData icon,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 55),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApprovalRequests() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAccounts,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Food Stall Account Approvals',
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          const Text(
            'Assign an available storefront to each pending '
            'Food Stall account.',
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],

          if (_accounts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Text(
                'There are no pending Food Stall accounts.',
              ),
            ),

          if (_availableStalls.isEmpty && _accounts.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'No unassigned storefronts are available.',
              ),
            ),

          ..._accounts.map(
            (account) => Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      account.email,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: _selectedStalls[account.userId],
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Assign storefront',
                      ),
                      items: _availableStalls.map((stall) {
                        return DropdownMenuItem<String>(
                          value: stall.id,
                          child: Text(stall.name),
                        );
                      }).toList(),
                      onChanged:
                          _approving || _availableStalls.isEmpty
                              ? null
                              : (value) {
                                  setState(() {
                                    _selectedStalls[account.userId] =
                                        value;
                                  });
                                },
                    ),

                    const SizedBox(height: 12),

                    FilledButton(
                      onPressed: _approving ||
                              _selectedStalls[account.userId] == null
                          ? null
                          : () => _approve(account),
                      child: const Text('Approve account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
