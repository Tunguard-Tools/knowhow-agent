# Knowhow Agent - OpenCode

Interna znalostna baza (Tunguard RAG) pre OpenCode.

## Co to je

OpenCode plugin, ktory pridava tri nastroje pre vyhladavanie v internnej
znalostnej baze (~10 000 dokumentov, 1.36 miliona chunkov):

| Nastroj | Popis | Rychlost |
|---|---|---|
| `knowhow.search` | Semantické vyhladavanie - vrati subory, sekcie, snippety | ~0.5 s |
| `knowhow.ask` | Syntetizovana odpoved cez vLLM | 5-30 s |
| `knowhow.status` | Statistiky indexu (pocet dokumentov, chunkov) | okamzite |
| `knowhow.collections` | Zoznam dostupnych kolekcii a koja je predvolena | okamzite |

## Predpoklady

- **OpenCode** nainstalovany a funkcny
- pristup na LAN `192.168.11.0/24` (RAG server bezi na `192.168.11.108:8100`)
- **API kluc** od administratora

## Instalacia

### 1. Spusti instalacny skript

```powershell
.\install-knowhow.ps1 -ApiKey "tvoj-bearer-token"
```

Alebo interaktivne (vyzada kluc):

```powershell
.\install-knowhow.ps1
```

### 2. Restartuj OpenCode

```
/reload
```

Alebo restartuj terminal s OpenCode.

### 3. Otestuj

```
/knowhow Co vieme o deliacich stenach medzi rurami tunela?
```

## Struktura suborov

```
knowhow-agent/
|-- install-knowhow.ps1      <- instalacny skript
|-- README.md
|-- plugins/
|   +-- knowhow-rag.ts       <- OpenCode plugin (3 MCP nastroje)
|-- instructions/
|   +-- knowhow.md           <- instrukcie pre agenta
+-- commands/
    +-- knowhow.md           <- prikaz /knowhow
```

Po instalacii su subory kopirovane do:

```
~/.config/opencode/
|-- plugins/knowhow-rag.ts
|-- instructions/knowhow.md
|-- commands/knowhow.md
+-- knowhow.key              <- API kluc
```

## Parameter -SourceDir

Ak mas subory na inom mieste (napr. siteova zdielana):

```powershell
.\install-knowhow.ps1 -SourceDir "\\server\zdielane\knowhow-agent" -ApiKey "token"
```

## Odinstalacia

```powershell
Remove-Item "$env:USERPROFILE\.config\opencode\plugins\knowhow-rag.ts"
Remove-Item "$env:USERPROFILE\.config\opencode\instructions\knowhow.md"
Remove-Item "$env:USERPROFILE\.config\opencode\commands\knowhow.md"
Remove-Item "$env:USERPROFILE\.config\opencode\knowhow.key"
```

## Riesenie problemov

| Problem | Riesenie |
|---|---|
| `knowhow.search failed: no API key` | Vloz kluc do `~/.config/opencode/knowhow.key` |
| `HTTP 401` | Neplatny kluc - pozadat administratora o novy |
| `HTTP 429` | Rate limit (120 req/min) - pockat |
| `connect timeout` | Nie si na LAN - pripoj sa na VPN alebo sit 192.168.11.x |
| Plugin nacitany nie je | Spusti `/reload` alebo restartuj OpenCode |