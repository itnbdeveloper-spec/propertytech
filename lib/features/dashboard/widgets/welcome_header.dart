import 'package:flutter/material.dart';
import 'dashboard_ui/dashboard_widgets.dart';

class WelcomeHeader extends StatelessWidget {
  final String userName;
  final String? dateText;

  const WelcomeHeader({super.key, required this.userName, this.dateText});

  @override
  Widget build(BuildContext context) {
    // HTML `.greet` has no date card — keep dateText unused for API compat.
    return DashGreet(userName: userName);
  }
}
