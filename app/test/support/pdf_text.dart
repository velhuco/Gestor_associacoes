import 'dart:convert';
import 'dart:typed_data';

/// The text an uncompressed PDF from the `pdf` package draws, word by word in drawing order, joined by spaces.
/// Its built-in fonts write each piece as a latin-1 literal string inside `[(...)]TJ`.
String pdfText(Uint8List bytes) {
  final s = latin1.decode(bytes);
  final words = <String>[];
  var i = 0;
  while ((i = s.indexOf('[(', i)) >= 0) {
    final b = StringBuffer();
    var j = i + 2;
    for (; j < s.length && s[j] != ')'; j++) {
      if (s[j] == r'\') {
        j++;
        b.write(switch (s[j]) { 'n' => '\n', 'r' => '\r', 't' => '\t', 'b' => '\b', 'f' => '\f', _ => s[j] });
      } else {
        b.write(s[j]);
      }
    }
    if (s.startsWith(')]TJ', j)) words.add(b.toString());
    i = j;
  }
  return words.join(' ');
}
