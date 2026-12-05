import 'package:flutter/material.dart';

import '../data/api.dart';
import 'common.dart';
import 'reports.dart';
import 'report_form.dart';
import 'rewards.dart';
import 'profile.dart';

class CampusShell extends StatefulWidget {
  final CampusApi api;
  const CampusShell({super.key, required this.api});
  @override
  State<CampusShell> createState() => _CampusShellState();
}

class _CampusShellState extends State<CampusShell> {
  late int selected;
  @override
  void initState() {
    super.initState();
    selected = widget.api.isStaff ? 0 : 1;
  }

  @override
  Widget build(BuildContext context) {
    final staff = widget.api.isStaff;
    final pages = staff
        ? <Widget>[
            ReportsPage(
              api: widget.api,
              dashboard: true,
              onViewReports: () => setState(() => selected = 1),
            ),
            ReportsPage(api: widget.api),
            ProfilePage(api: widget.api),
          ]
        : <Widget>[
            ReportForm(
              api: widget.api,
              onSaved: () => setState(() => selected = 1),
            ),
            ReportsPage(
              api: widget.api,
              onReport: () => setState(() => selected = 0),
            ),
            RewardsPage(api: widget.api),
            ProfilePage(api: widget.api),
          ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (!widget.api.online)
              Container(
                width: double.infinity,
                color: pale,
                padding: const EdgeInsets.all(5),
                child: const Text(
                  'Live updates reconnecting · Pull down to refresh',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ),
            Expanded(child: pages[selected]),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) => setState(() => selected = i),
        destinations: staff
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.assignment_outlined),
                  label: 'Reports',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ]
            : const [
                NavigationDestination(icon: Icon(Icons.add), label: 'Report'),
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.card_giftcard_outlined),
                  label: 'Rewards',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ],
      ),
    );
  }
}
