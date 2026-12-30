// Writes src/adhkar_texts.json: the words and source of every dhikr of the app, so that the
// dashboard can show what was shared. Copied from content/adhkar.json, never typed or edited.
// Run after the content changes: node scripts/texts.mjs
import { readFileSync, writeFileSync } from 'node:fs';

export const textsOf = (content) =>
  Object.fromEntries(content.adhkar.map((d) => [d.id, { text: d.text, source: d.source_text }]));

if (process.argv[1]?.endsWith('texts.mjs')) {
  const content = JSON.parse(readFileSync(new URL('../../content/adhkar.json', import.meta.url), 'utf8'));
  writeFileSync(new URL('../src/adhkar_texts.json', import.meta.url), `${JSON.stringify(textsOf(content), null, 1)}\n`);
}
