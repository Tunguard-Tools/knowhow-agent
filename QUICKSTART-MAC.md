# Knowhow Agent — Rýchly štart (Mac)

## Inštalácia (3 kroky)

```bash
# 1. Nainštaluj OpenCode
brew install opencode

# 2. Stiahni a nainštaluj knowhow agenta
git clone https://github.com/Tunguard-Tools/knowhow-agent.git
cd knowhow-agent
./install-knowhow.sh

# 3. Reštartuj OpenCode
opencode
```

## Test

```
/knowhow Čo vieme o tuneloch?
```

## Pridanie dokumentu

```bash
curl -X POST http://192.168.11.108:8100/ingest \
  -F "file=@dokument.pdf" \
  -F "section=Projekt"
```

---

**Viac detailov:** [INSTALL-MAC.md](INSTALL-MAC.md)