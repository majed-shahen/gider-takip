import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/error_messages.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'icon_tile.dart';
import '../l10n/l10n.dart';

/// Shows [builder] once every value in [values] has data, a spinner while
/// the first load is running, or a Turkish error with "Tekrar dene".
///
/// Data that is already on screen stays during a reload (e.g. after adding
/// rent); the spinner is only for the very first load.
class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.values,
    required this.onRetry,
    required this.builder,
  });

  final List<AsyncValue<Object?>> values;
  final VoidCallback onRetry;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    if (values.every((v) => v.hasValue)) return builder(context);

    for (final v in values) {
      if (v.hasError && !v.hasValue) {
        return ErrorRetryView(
          message: loadErrorMessageFor(v.error!),
          onRetry: onRetry,
        );
      }
    }
    return const LoadingView();
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 32),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// A failed load: what happened, and a "Tekrar dene" button.
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      child: Column(
        children: [
          IconTile.icon(
            Icons.cloud_off_outlined,
            colors: CategoryColor.neutral,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: AppTextStyles.small,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: Text(context.l10n.commonRetry),
          ),
        ],
      ),
    );
  }
}
