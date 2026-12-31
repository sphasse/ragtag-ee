# The Twelve Fragments: the phrase and the glyphs

`tools/make_glyphs.py` reads these and writes the arc's data and images:

- `bip39_english.txt`: the BIP-39 English word list, 2,048 words
  (https://github.com/bitcoin/bips/blob/master/bip-0039/english.txt, SHA-256
  `2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda`). BIP-39 is by Marek Palatinus, Pavol Rusnak,
  Aaron Voisine and Sean Bowe, licensed under the 2-clause BSD licence.
- `phrase.txt`: the phrase, the makers' message: "twelve voice one song, open gate, enter, truth wait beyond,
  welcome family" (the user, 2026-12-30; until then twelve random words, from 128 random bits drawn 2026-12-14).
  Every word is in the list, and the twelve are a valid BIP-39 seed phrase (the last word carries a 4-bit checksum:
  the tool refuses a phrase that fails it and lists the last words that fit). **It is a puzzle and nothing else: it
  has never held funds and never will.** Keep it out of any wallet.

Outputs (do not hand-edit; run `python3 tools/make_glyphs.py` again):

- `ee/ragtag/missions/fragments/data.lua`: `FRAGDATA.words` (the 2,048 words), `FRAGDATA.phrase` (the twelve word
  numbers by place), `FRAGDATA.glyph` (each place's image) and `FRAGDATA.ring` (each fragment's ring, which shapes
  its socket).
- `ee/ragtag/img/fragments/*.png`: one glyph per fragment, 512x512. Neutral file names, so a folder listing gives
  nothing away. They reach the bridge PCs only with the client install (EmptyEpsilon cannot send files).
