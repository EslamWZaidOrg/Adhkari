/// Minimal RFC 4180 CSV support that survives a round trip through Excel.
library;

const _bom = '\uFEFF';

String encodeCsv(List<List<String>> rows) {
  String cell(String value) => RegExp('[",;\t\r\n]').hasMatch(value)
      ? '"${value.replaceAll('"', '""')}"'
      : value;
  return _bom + rows.map((row) => '${row.map(cell).join(',')}\r\n').join();
}

/// Parses CSV text. The delimiter is detected from the first line because
/// Excel saves with ";" or a tab in some locales.
List<List<String>> decodeCsv(String input) {
  final text = input.startsWith(_bom) ? input.substring(1) : input;
  final delimiter = _detectDelimiter(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;

  void endCell() {
    row.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.length > 1 || row.single.isNotEmpty) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char != '"') {
        cell.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (char == '"' && cell.isEmpty) {
      quoted = true;
    } else if (char == delimiter) {
      endCell();
    } else if (char == '\n') {
      endRow();
    } else if (char != '\r') {
      cell.write(char);
    }
  }
  if (quoted) throw const FormatException('CSV has an unclosed quote');
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

String _detectDelimiter(String text) {
  final counts = {',': 0, ';': 0, '\t': 0};
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (char == '"') quoted = !quoted;
    if (quoted) continue;
    if (char == '\n') break;
    if (counts.containsKey(char)) counts[char] = counts[char]! + 1;
  }
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}
