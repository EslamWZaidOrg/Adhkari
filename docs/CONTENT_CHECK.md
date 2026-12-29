# Content check, 2026-12-28

An automatic comparison plus a reading of every text. It is **not** the human
review: all 382 records stay `pending`, and no text was changed.

## What was compared

| Check | Result |
|---|---|
| HadeethEnc rows in `content/raw/` against a new official download (ar v1.9.0, en v1.25.0) | 265 + 211 rows, 0 differences |
| Seen-Arabic `ar.json` against upstream `main` | identical |
| Tanzil file against a new official download, all 6236 verses | identical except the signs ۞ and ۩, which are not part of the words |
| The 75 records with verses against the new Tanzil copy | all match; 52 show part of a verse, marked as such |
| Texts and quoted virtues cut from hadiths | all verbatim, except the 6 tasbih records whose words come from another hadith (already asked in the review sheet) |
| English texts | 212 of 212 verbatim |
| Letters of the 313 other records against independent copies of the hadith books | 282 found exactly; the other 31 were read next to the nearest narration, or are verses. They are known differences in wording, spelling or the evening form, and no text is cut short |
| Vowel marks, word by word, against the same copies | 11 records with a likely mistake, in the source itself |

The independent copies are the npm packages `hadith` 1.3.0, `sahih-al-bukhari`
3.1.7, `sahih-muslim` 1.1.2 and `@kazishariar/hisnul-muslim-data` 1.0.3. They
were used for comparison only and are not in the repository or the app.

## For the reviewer to decide first

- Vowel marks: hadith-6335 (changes the meaning), 8289, 66055, 5021, 4967,
  3772, 3006, 10576, 5500, 65209 and morning-evening-024.
- Grade: morning-evening-012, 013, 014, 015, 017, 023, 024 and 029. Scholars
  differ on them, and at least one of their sources is graded weak or lower.

These 18 records are `withheld`: no build contains them until a reviewer
approves them. HadeethEnc has no other row with the same words to use instead.

Each point is a question in `content/review/adhkar_review.csv` and
`docs/CONTENT_TODO.md`.

## Limits

- Vowel marks could only be compared where the same words exist in a copy that
  has marks.
- The grades come from the `hadith` package, not from the printed books.
