import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'home_tab.dart';
import 'money_tab.dart';
import 'orders_tab.dart';
import 'profile_tab.dart';

/// Hosts the bottom-navigation tabs.
///
/// Each tab listens to [AppState] itself, so this shell only rebuilds when the
/// selected tab changes (and passes `active` so hidden tabs can pause polling).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});

  final AppState state;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.state.homeTabIndex;
    widget.state.addListener(_onAppStateChanged);
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onAppStateChanged);
      widget.state.addListener(_onAppStateChanged);
      _index = widget.state.homeTabIndex;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final next = widget.state.homeTabIndex;
    if (next != _index) setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeTab(
            state: state,
            onOpenTab: state.setHomeTabIndex,
            active: _index == 0,
          ),
          OrdersTab(
            state: state,
            onOpenTab: state.setHomeTabIndex,
            active: _index == 1,
          ),
          MoneyTab(
            state: state,
            onOpenTab: state.setHomeTabIndex,
            active: _index == 2,
          ),
          ProfileTab(state: state, onOpenTab: state.setHomeTabIndex),
        ],
      ),
    );
  }
}
