import 'package:flutter/material.dart';

/// Fits into the logo slot so saving never covers a toolbar action.
class AutoSaveIndicator extends StatelessWidget {
  const AutoSaveIndicator({super.key});

  @override
  Widget build(BuildContext context) => const Tooltip(
    message: 'Saving changes',
    child: SizedBox.square(
      dimension: 30,
      child: Padding(
        padding: EdgeInsets.all(5),
        child: CircularProgressIndicator(
          semanticsLabel: 'Saving changes',
          strokeWidth: 2,
        ),
      ),
    ),
  );
}
