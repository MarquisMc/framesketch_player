import 'dart:convert';

import '../../../core/utils/timecode_formatter.dart';
import '../models/frame_marker.dart';

String buildReferenceStudySheet({
  required String sourceTitle,
  String? youtubeUrl,
  required List<FrameMarker> markers,
}) {
  const escape = HtmlEscape();
  final title = escape.convert(sourceTitle);
  final sourceUri = Uri.tryParse(youtubeUrl ?? '');
  final sourceLine =
      sourceUri != null &&
          sourceUri.scheme == 'https' &&
          sourceUri.host == 'www.youtube.com'
      ? '<p><a href="${escape.convert(sourceUri.toString())}">$title</a></p>'
      : '<p>$title</p>';
  final poses = markers.where((marker) => marker.referencePose != null).toList()
    ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
  final cards = poses.map((marker) {
    final pose = marker.referencePose!;
    final time = TimecodeFormatter.format(
      Duration(milliseconds: marker.timeMs),
    );
    final blocking = pose.displayBlocking;
    return '''
      <article>
        <header><span>${escape.convert(pose.kind.label)}</span><time>$time</time></header>
        <h2>${escape.convert(marker.label)}</h2>
        <div class="stills">
          ${_figure(pose.referencePng, 'Reference')}
          ${blocking == null ? '' : _figure(blocking, 'Blocking')}
        </div>
        ${marker.note.isEmpty ? '' : '<p class="note">${escape.convert(marker.note)}</p>'}
      </article>''';
  }).join();
  return '''
<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Animation Reference Breakdown · $title</title>
<style>
  * { box-sizing: border-box; }
  body { margin: 0 auto; max-width: 76rem; padding: 2rem clamp(1rem, 5vw, 4rem);
    font: 1rem/1.5 system-ui, sans-serif; background: #f7f4ef; color: #252324; }
  h1 { margin: 0; line-height: 1.15; }
  a { color: #a32531; }
  main { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 21rem), 1fr)); gap: 1rem; }
  article { background: white; border: 1px solid #ded9d0; border-radius: 0.75rem;
    padding: 1rem; break-inside: avoid; overflow-wrap: anywhere; }
  article header { display: flex; justify-content: space-between; gap: 0.5rem; color: #812531; }
  time { font-family: monospace; }
  h2 { margin: 0.4rem 0 0.8rem; line-height: 1.2; }
  .stills { display: flex; gap: 0.5rem; }
  figure { flex: 1; min-width: 0; margin: 0; }
  img { display: block; width: 100%; aspect-ratio: 16 / 9; object-fit: contain; background: #221f20; }
  figcaption { font-size: 0.8rem; margin-top: 0.25rem; }
  .note { margin: 0.8rem 0 0; white-space: pre-wrap; }
  @media print { body { background: white; padding: 0; } }
</style>
<h1>Animation Reference Breakdown</h1>
$sourceLine
<main>$cards</main>
</html>
''';
}

String _figure(String png, String label) =>
    '<figure><img alt="$label pose" src="data:image/png;base64,${const HtmlEscape().convert(png)}">'
    '<figcaption>$label</figcaption></figure>';
