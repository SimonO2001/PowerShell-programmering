#!/usr/bin/env bash
#
# service_usage.sh
#
# Del 2 – Bash-version af Øvelse 3
#
# Scriptet:
#   - Henter alle aktive (running) systemd-services
#   - Finder MainPID for hver service via systemctl
#   - Henter CPU- og hukommelsesforbrug for processen via ps
#   - Sorterer efter CPU-forbrug (højeste først)
#   - Viser resultat som tabel
#   - Gemmer resultat i logfil i brugerens hjemmemappe
#

# 1. Tidsstempel og logfil-sti i $HOME
timestamp="$(date +%Y%m%d_%H%M%S)"
logfile="$HOME/service_usage_$timestamp.log"

# 2. Midlertidig fil til rå data
tmpfile="$(mktemp)"

# 3. Hent alle aktive services
systemctl list-units --type=service --state=running --no-legend --no-pager \
  | awk '{print $1}' | while read -r unit; do

    # 4. Hent MainPID for hver service
    mainpid="$(systemctl show "$unit" -p MainPID --value)"

    # Spring hvis PID ikke er valid
    if [ -z "$mainpid" ] || [ "$mainpid" -eq 0 ] 2>/dev/null; then
        continue
    fi

    # 5. Hent CPU og hukommelse via ps
    psout="$(ps -p "$mainpid" -o pid=,%cpu=,rss= 2>/dev/null)"
    if [ -z "$psout" ]; then
        continue
    fi

    pid="$(echo "$psout" | awk '{print $1}')"
    cpu="$(echo "$psout" | awk '{print $2}')"
    rss_kb="$(echo "$psout" | awk '{print $3}')"

    # 6. Konverter RSS KB → MB
    mem_mb="$(awk -v kb="$rss_kb" 'BEGIN { printf "%.2f", kb/1024 }')"

    # 7. Skriv linje til tmp-fil
    printf "%-40s %10s %10s %10s\n" "$unit" "$cpu" "$mem_mb" "$pid" >> "$tmpfile"
done

# 8. Sortér og udskriv
{
    printf "%-40s %10s %10s %10s\n" "SERVICE" "CPU(%)" "MEM(MB)" "PID"
    printf "%-40s %10s %10s %10s\n" "-------" "------" "-------" "---"
    sort -k2 -nr "$tmpfile"
} | tee "$logfile"

# 9. Ryd op
rm -f "$tmpfile"

echo ""
echo "Resultat gemt i logfil: $logfile"
