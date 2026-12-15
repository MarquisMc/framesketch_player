import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../player/providers/player_provider.dart';

// These are viewing preferences only. A new source starts fully visible.
final _source = Provider(
  (ref) => ref.watch(
    playerProvider.select(
      (s) => (s.currentSourceLabel, s.currentVideoPath, s.videoController),
    ),
  ),
);

final videoOpacityProvider = StateProvider<double>((ref) {
  ref.watch(_source);
  return 1;
});

final annotationsVisibleProvider = StateProvider<bool>((ref) {
  ref.watch(_source);
  return true;
});
