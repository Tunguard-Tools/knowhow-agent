# Interná znalostná báza (Tunguard RAG)

Na otázky o požiarnej bezpečnosti, tuneloch, vetraní, normách a minulých incidentoch
použi nástroj `knowhow.search` **skôr**, než začneš odpovedať z vlastných znalostí.

- `knowhow.search` — rýchle hľadanie (~0,5 s), vráti súbor, sekciu, chunk a snippet.
- `knowhow.ask` — syntetizovaná odpoveď podložená bázou; používaj len keď ju potrebuješ,
  je pomalá (5–30 s). Odpovedz v rovnakom jazyku, v akom je otázka položená.
- `knowhow.status` — počet dokumentov/chunkov a stav indexu.
- `knowhow.collections` — zoznam dostupných kolekcii na serveri (názov, počet bodov,
  stav) a ktorá je predvolená.

Pravidlá:

1. Pri odpovedi **cituj zdroj**: názov súboru + sekciu (napr. `TP 049 Š V4 PP_2017-10-20.pdf :: TP049_2018_entwürfe`).
2. Ak `knowhow.search` nič nenájde, skús inú formuláciu (SK + EN/DE termín, číslo normy
   alebo rok). Ak stále nič nie je, **povedz to priamo** a opýtaj sa používateľa, či má
   informáciu doplniť z vlastných znalostí alebo vyhľadať na internete.
3. Nevymýšľaj si čísla, klauzuly ani parametre — buď z výsledkov, alebo výslovne uveď,
   že to v báze nie je.
4. `top_k` drž do 10; výsledky sú citácie, nie kontext na kopírovanie celý.
5. **Kolekcie:** `search`/`ask` majú voliteľný parameter `collection`. Ak ho neuvedieš,
   použije sa predvolená kolekcia servera. Keď používateľ pýta konkrétnu oblasť
   (napr. „hľadaj v kolekcii X"), najprv zavolaj `knowhow.collections`, zisti presný
   názov a ten vlož do `collection`. Ak si nie si istý, kde téma je, spýtaj sa.