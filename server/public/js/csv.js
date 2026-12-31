// The review sheets: the same CSV that tool/src/csv.dart writes and reads.

export function parseCsv(input) {
  const text = input.replace(/^\uFEFF/, '');
  // Excel saves with ";" or a tab in some locales: the header line tells which.
  const header = text.slice(0, text.indexOf('\n') + 1 || text.length);
  const delimiter = [',', ';', '\t'].reduce((a, b) => (header.split(b).length > header.split(a).length ? b : a));
  const rows = [];
  let row = [];
  let cell = '';
  let quoted = false;
  const endRow = () => {
    row.push(cell);
    cell = '';
    if (row.length > 1 || row[0] !== '') rows.push(row);
    row = [];
  };
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (text[i + 1] === '"') cell += text[++i];
      else quoted = false;
    } else if (c === '"' && cell === '') quoted = true;
    else if (c === delimiter) {
      row.push(cell);
      cell = '';
    } else if (c === '\n') endRow();
    else if (c !== '\r') cell += c;
  }
  if (quoted) throw new Error('unclosed quote');
  if (cell !== '' || row.length) endRow();
  return rows;
}

export function writeCsv(rows) {
  const cell = (v) => (/[",;\t\r\n]/.test(v) ? `"${v.replaceAll('"', '""')}"` : v);
  return `\uFEFF${rows.map((r) => `${r.map(cell).join(',')}\r\n`).join('')}`;
}
