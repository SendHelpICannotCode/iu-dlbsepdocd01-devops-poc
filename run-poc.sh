#!/usr/bin/env bash
# Lokaler PoC-Lauf zu PLF v1.1 (C1-C6). Kein Registry-Push, keine
# externen Accounts, kein GitHub-Actions-Lauf: belegt ist nur dieser
# lokale Lauf. Die Pipeline-Definition liegt in
# .github/workflows/pipeline.yml und wird erst im eigenen Repository
# (nach Kais Freigabe) durch Codeaenderungen ausgeloest (C2).
#
# Ablauf je Lauf (Reihenfolge wie pipeline.yml):
#   C2 Unit-Tests vor Build -> C3 Image einmal bauen ->
#   C4 Dev per Compose + Integrationstest -> C5 menschliche Freigabe
#   (APPROVE_STAGING=1, freigebende Person in APPROVER) ->
#   C4 Staging per Compose (gleiches Image) + Integrationstest ->
#   C6 Metrik-Zeile in logs/metrics.csv
# Gemessen werden drei vollstaendige Laeufe plus ein Lauf ohne
# Freigabe, der vor Staging stoppen muss (Gate-Beleg, C5).
set -u
cd "$(dirname "$0")/.."
export TZ=Europe/Berlin
LOG=poc/logs/poc-run.log
METRICS=poc/logs/metrics.csv
mkdir -p poc/logs
: > "$LOG"
echo "lauf,ausloeser,freigabe,ergebnis,unit_s,build_s,dev_s,staging_s,lead_time_s,image_id" > "$METRICS"

now_ms() { date +%s%3N; }
log() { echo "$*" | tee -a "$LOG"; }
cleanup() {
  docker compose -p hallo-welt-poc -f poc/docker-compose.yml --profile dev --profile staging down >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

wait_healthy() { # $1=container
  for i in $(seq 1 30); do
    st=$(docker inspect -f '{{.State.Health.Status}}' "$1" 2>/dev/null || echo none)
    [ "$st" = healthy ] && return 0
    sleep 1
  done
  return 1
}

run_once() { # $1=laufnr $2=approve(0/1)
  local n="$1" approve="$2"
  local t0 t1 t2 t3 t4 rc=0 result=erfolg
  log "=== Lauf $n Start $(date '+%Y-%m-%d %H:%M:%S %Z') approve_staging=$approve ==="
  t0=$(now_ms)
  (cd poc && python3 -m unittest -v test_app) >>"$LOG" 2>&1; rc=$?
  t1=$(now_ms); log "C2 Unit-Tests vor Build exit=$rc dauer_ms=$((t1-t0))"
  [ $rc -ne 0 ] && result=fehlgeschlagen-unit
  if [ "$result" = erfolg ]; then
    docker build --build-arg APP_VERSION=dev -t hallo-welt-poc:v1 poc >>"$LOG" 2>&1; rc=$?
    t2=$(now_ms); log "C3 Docker-Build exit=$rc dauer_ms=$((t2-t1))"
    [ $rc -ne 0 ] && result=fehlgeschlagen-build
  else t2=$t1; fi
  local image_id
  image_id=$(docker image inspect hallo-welt-poc:v1 --format '{{.Id}}' 2>/dev/null || echo unbekannt)
  log "C3 Image-Id=$image_id (lokal, kein Registry-Digest)"
  if [ "$result" = erfolg ]; then
    POC_IMAGE=hallo-welt-poc:v1 docker compose -p hallo-welt-poc -f poc/docker-compose.yml --profile dev up -d --force-recreate >>"$LOG" 2>&1
    wait_healthy hallo-welt-poc-dev; rc=$?
    if [ $rc -eq 0 ]; then
      BASE_URL=http://127.0.0.1:18080 EXPECTED_VERSION=dev python3 poc/integration_test.py >>"$LOG" 2>&1; rc=$?
    fi
    t3=$(now_ms); log "C4 Dev-Deploy+Health+Integration exit=$rc dauer_ms=$((t3-t2))"
    [ $rc -ne 0 ] && result=fehlgeschlagen-dev
  else t3=$t2; fi
  # C5: menschliche Freigabe vor Staging. Ohne Freigabe stoppt der Lauf.
  if [ "$result" = erfolg ] && [ "$approve" != "1" ]; then
    log "C5 GATE: keine Freigabe erteilt (APPROVE_STAGING!=1) -> Staging wird NICHT bereitgestellt. Lauf endet vor Staging."
    result=gate-blockiert
    t4=$t3
  elif [ "$result" = erfolg ]; then
    log "C5 GATE: Freigabe erteilt durch ${APPROVER:-nicht-benannt} fuer Image $image_id (lokal simuliert, keine Environment-Protection)"
    POC_IMAGE=hallo-welt-poc:v1 docker compose -p hallo-welt-poc -f poc/docker-compose.yml --profile staging up -d --force-recreate >>"$LOG" 2>&1
    wait_healthy hallo-welt-poc-staging; rc=$?
    if [ $rc -eq 0 ]; then
      BASE_URL=http://127.0.0.1:18081 EXPECTED_VERSION=staging python3 poc/integration_test.py >>"$LOG" 2>&1; rc=$?
    fi
    t4=$(now_ms); log "C4 Staging-Deploy+Health+Integration exit=$rc dauer_ms=$((t4-t3))"
    [ $rc -ne 0 ] && result=fehlgeschlagen-staging
  else t4=$t3; fi
  local unit_s build_s dev_s staging_s lead_s
  unit_s=$(awk "BEGIN{printf \"%.2f\", ($t1-$t0)/1000}")
  build_s=$(awk "BEGIN{printf \"%.2f\", ($t2-$t1)/1000}")
  dev_s=$(awk "BEGIN{printf \"%.2f\", ($t3-$t2)/1000}")
  staging_s=$(awk "BEGIN{printf \"%.2f\", ($t4-$t3)/1000}")
  lead_s=$(awk "BEGIN{printf \"%.2f\", ($t4-$t0)/1000}")
  echo "$n,lokal-run-poc.sh,$approve,$result,$unit_s,$build_s,$dev_s,$staging_s,$lead_s,$image_id" >> "$METRICS"
  log "C6 Metrik Lauf $n: ergebnis=$result lead_time_s=$lead_s (unit=$unit_s build=$build_s dev=$dev_s staging=$staging_s)"
  cleanup
  [ "$result" = erfolg ] || [ "$result" = gate-blockiert ]
}

log "PoC-Start $(date '+%Y-%m-%d %H:%M:%S %Z') Host=$(hostname) User=$(id -un)"
docker --version | tee -a "$LOG"; docker compose version | tee -a "$LOG"; python3 --version 2>&1 | tee -a "$LOG"
# Scan-Verfuegbarkeit ehrlich pruefen (kein Ergebnis erfinden)
command -v trivy >>"$LOG" 2>&1; log "trivy command -v exit=$? (1 = nicht installiert)"
docker scout version >>"$LOG" 2>&1; log "docker scout exit=$? (Plugin nicht verfuegbar = Image-Scan nicht ausgefuehrt)"

export APPROVER="${APPROVER:-Kai Beckmann (lokale Simulation)}"
fails=0
for n in 1 2 3; do run_once "$n" 1 || fails=$((fails+1)); done
run_once 4 0 || fails=$((fails+1))

log "=== ZUSAMMENFASSUNG $(date '+%Y-%m-%d %H:%M:%S %Z') ==="
cat "$METRICS" | tee -a "$LOG"
awk -F, 'NR>1 && $4=="erfolg"{n++; s+=$9; if(min==""||$9<min)min=$9; if($9>max)max=$9}
  END{if(n>0) printf "C6 Auswertung: %d/%d vollstaendige Laeufe erfolgreich, Lead Time Mittel %.2f s, Min %.2f s, Max %.2f s\n", n, n, s/n, min, max}' "$METRICS" | tee -a "$LOG"
log "Hinweis: lokale Laeufe auf kDev, kein GitHub-Actions-Lauf, kein Registry-Digest, Freigabe nur lokal simuliert."
[ "$fails" -eq 0 ]
