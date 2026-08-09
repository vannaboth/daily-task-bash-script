#!/bin/bash

set -euo pipefail

LOGFILE="${1:-./logs/nginx.log}"

die(){
	echo "ERROR $*" >&2
	exit 1
}

# --- Validate input ---
[[ -f "$LOGFILE" ]] || die "Log file not found: $LOGFILE"
[[ -r "$LOGFILE" ]] || die "Log file not readable: $LOGFILE"

# Top 5 IPs (first column, easy with default field separator)
top_ips(){
	echo "Top 5 IP addresses with the most requests:"
	awk '{print $1}' "$LOGFILE" | sort | uniq -c | sort -nr | head -5 | \
		awk '{printf "%s - %s requests\n", $2, $1}'
}

# Top 5 paths (split request by " and then by space)
top_paths() {
    echo "Top 5 most requested paths:"
    awk -F\" '{split($2, req, " "); print req[2]}' "$LOGFILE" | sort | uniq -c | sort -nr | head -5 | \
        awk '{printf "%s - %s requests\n", $2, $1}'
}

# Top 5 status codes (first word between request and referrer quotes)
top_status() {
    echo "Top 5 most response status codes:"
    awk -F\" '{split($3, a, " "); print a[1]}' "$LOGFILE" | sort | uniq -c | sort -nr | head -5 | \
        awk '{printf "%s - %s requests\n", $2, $1}'
}

# Top 5 user agents (last quoted string, field 6)
top_user_agents() {
	echo "Top 5 most response status codes:"
	awk -F\" '{print $6}' "$LOGFILE" | sort | uniq -c | sort -nr | head -5 | \
        awk '{printf "%s - %s requests\n", $2, $1}'
}

echo "Analyzing: $LOGFILE"
echo "================================="
top_ips
echo ""
top_paths
echo ""
top_status
echo ""
top_user_agents

