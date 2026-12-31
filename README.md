# Hallo-Welt-PoC (DLBSEPDOCD01_D, Versuch 2, PLF v1.1)

Minimaler eigener PoC: eine Webanwendung (nur Python-Standardbibliothek,
Endpunkte `/` und `/health`), eine Pipeline-Definition, zwei lokale
Umgebungen. Ehrlicher lokaler Beleg auf kDev; kein Produktiv- und noch
kein GitHub-Actions-Beleg, keine externen Accounts, kein Registry-Push.

## Zuordnung zu den Kernelementen C1-C6

| Element | Umsetzung im PoC |
|---|---|
| C1 Versionskontrolle | Quellcode, `Dockerfile`, `docker-compose.yml` und Pipeline-Definition (`.github/workflows/pipeline.yml`) liegen in einem Repository; Branching: kurzlebige `feature/*`-Branches, Merge nach Review und grüner CI in den geschützten Hauptzweig `main`, Release nur von `main`, kein langlebiger Release-Branch. |
| C2 CI | `pipeline.yml` startet per `push` auf `main` bei Codeänderungen (Pfadfilter) und bei Pull Requests: Unit-Tests vor dem Build, danach Image-Build und Integrationstest. Handstart (`workflow_dispatch`) ist nur Zusatzweg für die Freigabe. Lokal belegt durch `run-poc.sh`. |
| C3 Containerisierung | `Dockerfile` paketiert die Anwendung als Image (Basis-Image per Digest gepinnt, nicht privilegierter Benutzer, Healthcheck). |
| C4 Bereitstellung | `docker-compose.yml` mit Profilen `dev` (Port 18080) und `staging` (Port 18081, stellvertretend für Produktion); gleiches Image, nur Umgebungsvariable und Port unterscheiden sich. Lokal/kostenfrei, wie in PLF v1.1 zulässig. |
| C5 Freigabesteuerung | Staging-Job hängt an Environment `staging` (Required Reviewer = benannte Person, nicht Autorin/Autor der Änderung) plus Dispatch-Input `approve_staging` als dokumentierter Zusatzweg. Lokal simuliert `run-poc.sh` die Freigabe über `APPROVE_STAGING`/`APPROVER`; Lauf 4 ohne Freigabe stoppt nachweislich vor Staging. |
| C6 Feedback | Jeder Lauf schreibt Protokoll (`logs/poc-run.log`) und Metrik-Zeile (`logs/metrics.csv`): Ergebnis, Phasendauern, Lead Time (Start Unit-Tests bis Staging-Integrationstest). In GitHub zusätzlich Step Summary je Lauf. |

## Ausführen (lokal)

```bash
bash poc/run-poc.sh   # drei vollständige Läufe + ein Gate-Lauf ohne Freigabe
```

## Offene Schritte bis zum Repository-Beleg

1. Eigenes Repository anlegen und `poc/` als Repo-Wurzel übernehmen
   (erst nach Kais Freigabe; bisher kein Push).
2. Environment `staging` mit Required Reviewer konfigurieren.
3. Codeänderung pushen, Pipeline-Lauf abwarten, Screenshot mit
   Konto-/Repository-Name und Datum in die Arbeit übernehmen und
   Repository-Link im Anhang eintragen (Platzhalter in der Arbeit).
