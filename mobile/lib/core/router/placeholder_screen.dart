import 'package:flutter/material.dart';

/// Temporary screen used by every route until the real screen is built in
/// `features/<feature>/presentation/`.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(title, style: Theme.of(context).textTheme.headlineLarge),
      ),
    );
  }
}
