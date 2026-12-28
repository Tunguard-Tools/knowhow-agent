---
description: Otázka na internú Tunguard RAG bázu (knowhow.search)
---
Použi nástroj `knowhow.search` na zodpovedanie tejto otázky z internej znalostnej bázy:

$ARGUMENTS

Postup:
1. Zavolaj `knowhow.search` (top_k 5–8). Ak nič nenájde, skús inú formuláciu (SK + EN/DE termín, číslo normy, rok).
2. Odpovedz v tom istom jazyku, v akom bola otázka položená, a pri každom tvrdení cituj názov súboru + sekciu.
3. Ak to v báze nie je, povedz to priamo a opýtaj sa, či máš informáciu doplniť
   z vlastných znalostí alebo vyhľadať na internete. Nedopĺňaj bez súhlasu.

Ak používateľ výslovne špecifikuje kolekciu (alebo téma jasne patrí do inej než predvolenej),
najprv zavolaj `knowhow.collections`, nájdi presný názov a vlož ho do parametra `collection`
nástroja `knowhow.search`. Bez explicitnej požiadavky použij predvolenú kolekciu.