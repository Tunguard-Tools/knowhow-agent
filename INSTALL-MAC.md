# Knowhow Agent — Inštalácia pre Mac

## 1. Inštalácia OpenCode

```bash
# Homebrew (odporúčané)
brew install opencode

alebo inštalátor:
curl -fsSL https://opencode.ai/install.sh | bash
```

Over inštaláciu:
```bash
opencode --version
```

## 2. Inštalácia knowhow agenta

### Klinutie repozitára
```bash
git clone https://github.com/Tunguard-Tools/knowhow-agent.git
cd knowhow-agent
```

### Spustenie inštalátora
```bash
./install-knowhow.sh
```

Alebo manuálne:
```bash
# Vytvor adresáre
mkdir -p ~/.config/opencode/{plugins,instructions,commands}

# Skopíruj súbor
cp plugins/knowhow-rag.ts ~/.config/opencode/plugins/
cp instructions/knowhow.md ~/.config/opencode/instructions/
cp commands/knowhow.md ~/.config/opencode/commands/
```

## 3. Reštart OpenCode

```bash
# V OpenCode TUI
/reload

alebo reštartuj terminál
```

## 4. Test

```bash
# Otvor OpenCode
opencode

# V OpenCode zadaj:
/knowhow Čo vieme o tuneloch?
```

Alebo priamo:
```
hľadaj informácie o vetraní tunela
```

## 5. Pridávanie dokumentov

### RAG API endpoint

Dokumenty sa ingestsujú cez HTTP API na `192.168.11.108:8100`.

**Endpoint:** `POST /ingest`

**Parametre:**
- `file` (povinný) — súbor na ingest (multipart/form-data)
- `section` (voliteľný) — označenie sekcie pre metadata

**Podporované formáty:** pdf, doc, docx, ppt, pptx, txt, md, rtf, html, htm

**Max veľkosť:** 50 MB

**Cieľová kolekcia:** `technical` (vždy)

### Príklady použitia

#### PowerShell (Windows)
```powershell
curl -X POST http://192.168.11.108:8100/ingest `
  -F "file=@dokument.pdf" `
  -F "section=ProjektXYZ"
```

#### Bash (Linux/Mac)
```bash
curl -X POST http://192.168.11.108:8100/ingest \
  -F "file=@dokument.pdf" \
  -F "section=ProjektXYZ"
```

#### Python
```python
import requests

url = "http://192.168.11.108:8100/ingest"
files = {"file": open("dokument.pdf", "rb")}
data = {"section": "ProjektXYZ"}

response = requests.post(url, files=files, data=data)
print(response.json())
```

### Odpoveď API

```json
{
  "status": "ok",
  "file": "dokument.pdf",
  "user": "anonymous",
  "collection": "technical",
  "chunks": 42,
  "chars": 15234,
  "took_ms": 1250,
  "t_extract": 0.3,
  "t_embed": 0.8,
  "t_upsert": 0.15
}
```

## 6. Dostupné nástroje v OpenCode

Po inštalácii má agent prístup k týmto nástrojom:

| Nástroj | Popis | Rýchlosť |
|---------|-------|----------|
| `knowhow.search` | Rýchlé vyhľadávanie | ~0.5 s |
| `knowhow.ask` | Syntetizovaná odpoveď cez LLM | 5-30 s |
| `knowhow.status` | Štatistiky indexu | okamžité |
| `knowhow.collections` | Zoznam kolekcii | okamžité |

## 7. Príklady otázok

```
/knowhow Aké sú požiadavky na vetranie tunela podľa TP 98?

hľadaj informácie o požiarny odolnosti konštrukcií

Čo vieme o tuneli Soroška?

aké sú ceny za rizikovú analýzu v kolekcii finance?
```

## 8. Riešenie problémov

| Problém | Riešenie |
|---------|----------|
| `knowhow.search failed` | Skontroluj, či beží RAG server na 192.168.11.108:8100 |
| `HTTP 429` | Rate limit (120 req/min) — počkaj chvíľu |
| `connect timeout` | Nie si na LAN (192.168.11.0/24) — pripoj sa na VPN |
| Plugin sa nenačítal | Spusti `/reload` alebo reštartuj OpenCode |
| `Unsupported file type` | Použi podporovaný formát (pdf, docx, txt, ...) |
| `File too large` | Maximum je 50 MB |

## 9. Štruktúra súborov

```
~/.config/opencode/
├── plugins/
│   └── knowhow-rag.ts      <- OpenCode plugin
├── instructions/
│   └── knowhow.md           <- Inštrukcie pre agenta
├── commands/
│   └── knowhow.md           <- Príkaz /knowhow
└── knowhow.key              <- API kľúč (voliteľný)
```

## 10. Odinštalácia

```bash
rm ~/.config/opencode/plugins/knowhow-rag.ts
rm ~/.config/opencode/instructions/knowhow.md
rm ~/.config/opencode/commands/knowhow.md
rm ~/.config/opencode/knowhow.key  # ak existuje
```

## Poznámky

- **Auth je vypnutá** — API accepts anonymous requests (zatiaľ)
- **Hybrid search** je zapnutý (BM25 + dense)
- **Kolekcie:** `technical` (1.43M bodov), `finance` (3.6k bodov)
- **Ingest ide len do `technical`** — nie je možné vybrať inú kolekciu cez API

## Podpora

Pri problémoch kontaktuj administrátora RAG servera alebo otvor issue na GitHub.