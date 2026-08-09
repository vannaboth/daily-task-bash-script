#!/bin/bash
# server-stats.sh – cross-platform server performance stats
# Works on Linux (all distros) and macOS

OS=$(uname)
DATE=$(date)
HOSTNAME=$(hostname)


# ------------------------------------------------------------
# CPU Usage
# ------------------------------------------------------------
get_cpu_usage() {
	echo "--- CPU Usage ----"
	if [ "$OS" = "Linux" ]; then
		
		read cpu user nice system idle iowait irq softirq steal guest < /proc/stat
		total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
		idle1=$idle
		
		sleep 0.5
		
		read cpu user nice system idle iowait irq softirq steal guest < /proc/stat
		
		total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
		idle2=$idle
		total_diff=$((total2 - total1))
		idle_diff=$((idle2 - idle1))
		cpu_usage=$(echo "scale=2; (1 - $idle_diff / $total_diff) * 100" | bc)
	
	elif [[ "$OS" = "Darwin" ]]; then
		# Parse top output on macOS
        cpu_line=$(top -l 1 -n 0 | grep "CPU usage")
         # Example: "CPU usage: 5.12% user, 12.45% sys, 82.42% idle"
        idle=$(echo "$cpu_line" | awk -F'[,%]' '{for(i=1;i<=NF;i++) if($i ~ /idle/) print $(i-1)}')
        if [ -z "$idle" ]; then
        	# Fallback: compute from user + sys
        	user=$(echo "$cpu_line" | awk -F'[,%]' '{print $1}' | awk '{print $NF}')
        	sys=$(echo "$cpu_line" | awk -F'[,%]' '{print $2}' | awk '{print $1}')
        	idle=$(echo "scale=2; 100 - $user - $sys" | bc)
        fi
        cpu_usage=$(echo "scale=2; 100 - $idle" | bc)
	
	else
		echo "Unsupported OS"
		exit 1
	
	fi
	echo "Total CPU Usage: ${cpu_usage}%"
    echo ""
}

# ------------------------------------------------------------
# Memory Usage
# ------------------------------------------------------------
get_memory_usage() {
    echo "--- Memory Usage ---"

    if [ "$OS" = "Linux" ]; then

        mem_info=$(free -m | awk '/^Mem:/ {
            print $2, $3, $7
        }')

        read -r total_mem used_mem available_mem <<< "$mem_info"

        if [ "$total_mem" -gt 0 ]; then
            mem_usage_percent=$(echo "scale=2; $used_mem * 100 / $total_mem" | bc)
        else
            mem_usage_percent="0.00"
        fi

        printf "Total Memory : %d MB\n" "$total_mem"
        printf "Used Memory  : %d MB (%s%%)\n" "$used_mem" "$mem_usage_percent"
        printf "Available    : %d MB\n" "$available_mem"

    elif [ "$OS" = "Darwin" ]; then

        phys_line=$(top -l 1 -n 0 | grep "PhysMem")

        total_mem_bytes=$(sysctl -n hw.memsize)
        total_mem_gb=$(echo "scale=2; $total_mem_bytes / 1024 / 1024 / 1024" | bc)

        # Get the value before "used"
        used_str=$(echo "$phys_line" | awk '{
            for (i = 1; i <= NF; i++) {
                if ($i == "used") {
                    print $(i-1)
                    exit
                }
            }
        }')

        # Get the value before "unused" / "unused."
        unused_str=$(echo "$phys_line" | awk '{
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^unused[.]?$/) {
                    print $(i-1)
                    exit
                }
            }
        }')

        convert_to_gb() {
            local val="$1"

            if [ -z "$val" ]; then
                echo "0.00"
                return
            fi

            local unit="${val: -1}"
            local num="${val%?}"

            case "$unit" in
                G|g)
                    echo "$num"
                    ;;
                M|m)
                    echo "scale=2; $num / 1024" | bc
                    ;;
                K|k)
                    echo "scale=2; $num / 1024 / 1024" | bc
                    ;;
                T|t)
                    echo "scale=2; $num * 1024" | bc
                    ;;
                B|b)
                    echo "scale=2; $num / 1024 / 1024 / 1024" | bc
                    ;;
                *)
                    echo "0.00"
                    ;;
            esac
        }

        used_gb=$(convert_to_gb "$used_str")
        unused_gb=$(convert_to_gb "$unused_str")

        total_mem_gb=$(printf "%.0f" "$total_mem_gb")
        used_gb=$(printf "%.2f" "$used_gb")
        unused_gb=$(printf "%.2f" "$unused_gb")

        if [ "$total_mem_gb" -gt 0 ]; then
            mem_usage_percent=$(echo "scale=2; $used_gb * 100 / $total_mem_gb" | bc)
        else
            mem_usage_percent="0.00"
        fi

        printf "Total Memory : %s GB\n" "$total_mem_gb"
        printf "Used Memory  : %s GB (%s%%)\n" "$used_gb" "$mem_usage_percent"
        printf "Free Memory  : %s GB\n" "$unused_gb"

    else
        echo "Unsupported OS"
        return 1
    fi

    echo ""
}

# ------------------------------------------------------------
# Disk Usage
# ------------------------------------------------------------
get_disk_usage() {
    echo "--- Disk Usage ---"

    if [ "$OS" = "Darwin" ]; then

        disk_info=$(diskutil info /)

        total_bytes=$(echo "$disk_info" |
            sed -n 's/.*Container Total Space:.*(\([0-9]*\) Bytes).*/\1/p')

        free_bytes=$(echo "$disk_info" |
            sed -n 's/.*Container Free Space:.*(\([0-9]*\) Bytes).*/\1/p')

        if [ -n "$total_bytes" ] && [ -n "$free_bytes" ]; then

            used_bytes=$((total_bytes - free_bytes))

            total_gb=$(echo "scale=2; $total_bytes / 1024 / 1024 / 1024" | bc)
            used_gb=$(echo "scale=2; $used_bytes / 1024 / 1024 / 1024" | bc)
            free_gb=$(echo "scale=2; $free_bytes / 1024 / 1024 / 1024" | bc)

            usage_percent=$(echo "scale=2; $used_bytes * 100 / $total_bytes" | bc)

            printf "Total Disk   : %s GB\n" "$total_gb"
            printf "Used Disk    : %s GB (%s%%)\n" "$used_gb" "$usage_percent"
            printf "Free Disk    : %s GB\n" "$free_gb"

        else
            echo "Unable to determine disk usage"
        fi

    elif [ "$OS" = "Linux" ]; then

        disk_info=$(df -B1 / | awk 'NR==2 {
            print $2, $3, $4
        }')

        read -r total_bytes used_bytes free_bytes <<< "$disk_info"

        total_gb=$(echo "scale=2; $total_bytes / 1024 / 1024 / 1024" | bc)
        used_gb=$(echo "scale=2; $used_bytes / 1024 / 1024 / 1024" | bc)
        free_gb=$(echo "scale=2; $free_bytes / 1024 / 1024 / 1024" | bc)

        usage_percent=$(echo "scale=2; $used_bytes * 100 / $total_bytes" | bc)

        printf "Total Disk   : %s GB\n" "$total_gb"
        printf "Used Disk    : %s GB (%s%%)\n" "$used_gb" "$usage_percent"
        printf "Free Disk    : %s GB\n" "$free_gb"

    else
        echo "Unsupported OS"
        return 1
    fi

    echo ""
}

# ------------------------------------------------------------
# Top 5 Processes by CPU
# ------------------------------------------------------------
top_cpu_processes() {
    echo "--- Top 5 Processes by CPU ---"
    if [ "$OS" = "Linux" ]; then
        ps aux --sort=-%cpu | head -6 | awk '{printf "%-10s %-10s %-8s %-8s %s\n", $1, $2, $3, $4, $11}'
    else
        ps aux | sort -nrk 3 | head -6 | awk '{printf "%-10s %-10s %-8s %-8s %s\n", $1, $2, $3, $4, $11}'
    fi
    echo ""
}

# ------------------------------------------------------------
# Top 5 Processes by Memory
# ------------------------------------------------------------
top_mem_processes() {
    echo "--- Top 5 Processes by Memory ---"
    if [ "$OS" = "Linux" ]; then
        ps aux --sort=-%mem | head -6 | awk '{printf "%-10s %-10s %-8s %-8s %s\n", $1, $2, $3, $4, $11}'
    else
        ps aux | sort -nrk 4 | head -6 | awk '{printf "%-10s %-10s %-8s %-8s %s\n", $1, $2, $3, $4, $11}'
    fi
    echo ""
}

# ------------------------------------------------------------
# System Info (OS Version)
# ------------------------------------------------------------
system_info(){
	echo "--- Syetem info ----"
	if [ "$OS" = "Linux" ]; then
		if [ -f /etc/os-release ]; then
			. /etc/os-release
			echo "OS: $PRETTY_NAME"
		elif command -v lsb_release &>/dev/null; then
			lsb_release -d | cut -f2
		else
			echo "OS: Linux (version unknown)"
		fi
	elif [ "$OS" = "Darwin" ]; then
        version=$(sw_vers -productVersion)
        build=$(sw_vers -buildVersion)
        echo "OS: macOS $version (Build $build)"
    fi
    echo ""

}

# ------------------------------------------------------------
# Uptime & Load
# ------------------------------------------------------------
uptime_load() {
    echo "--- Uptime & Load ---"
    uptime
    echo ""
}

# ------------------------------------------------------------
# Logged In Users
# ------------------------------------------------------------
logged_in_users() {
    echo "--- Logged In Users ---"
    who
    echo ""
}

# ============================================================
# Main execution
# ============================================================
echo "==================================="
echo "      SERVER PERFORMANCE STATS     "
echo "==================================="
echo "Generated on: $DATE"
echo "Hostname: $HOSTNAME"
echo ""

get_cpu_usage
get_memory_usage
get_disk_usage
top_cpu_processes
top_mem_processes
system_info
uptime_load
logged_in_users

echo "==================================="