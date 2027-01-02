#!/bin/zsh -f
# <xbar.title>UPS</xbar.title>
# <xbar.desc>Read-only NUT telemetry and this Mac's reported shutdown mode</xbar.desc>
# <swiftbar.runInBash>false</swiftbar.runInBash>
# <swiftbar.hideAbout>true</swiftbar.hideAbout>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
# <swiftbar.hideLastUpdated>true</swiftbar.hideLastUpdated>
# <swiftbar.hideDisablePlugin>true</swiftbar.hideDisablePlugin>
# <swiftbar.hideSwiftBar>true</swiftbar.hideSwiftBar>
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
base=/Library/UPSClient

# The UPS address comes from the installed client. Two settings are optional:
#   defaults write local.ups-menu name "Office UPS"
#   defaults write local.ups-menu page "http://ups.example.net/"
setting() { # key, pattern the whole value must match
    local value
    value=$(defaults read local.ups-menu "$1" 2>/dev/null) && [[ $value =~ "^($2)\$" ]] && print -r -- "$value"
}

# A successful upsc query says nothing about the local monitor. Match the launcher's
# startup record to the live launchd parent and its unprivileged worker.
monitor() {
    local job pid record processes
    local -a lines
    mode=Unknown
    worker=Unknown
    [[ -d $base ]] || { worker="Not installed"; return; }
    processes=$(ps -axww -o pid=,ppid=,user=,comm=) || return
    job=$(launchctl print system/local.ups-client 2>/dev/null) || job=""
    pid=$(awk '$1 == "pid" && $2 == "=" {print $3; exit}' <<< "$job")
    worker=$(awk -v exe="$base/nut/sbin/upsmon" -v pid="$pid" '
        $4 == exe {
            count++
            if ($1 == pid && $3 == "root") parent++
            if ($2 == pid && $3 == "_upsclient") child++
        }
        END {
            if (!count) print "Not running"
            else if (count == 2 && parent == 1 && child == 1) print "Running"
            else print "Unknown"
        }' <<< "$processes")
    [[ $worker == Running && $pid == <1-> && -r $base/log/loaded ]] || return
    record=$(< "$base/log/loaded") || return
    lines=("${(@f)record}")
    [[ $#lines == 3 && $lines[1] == "pid=$pid" && $lines[2] =~ '^conf=[a-f0-9]{64}$' ]] || return
    case $lines[3] in
        "shutdown=$base/log-only") mode="Log only" ;;
        "shutdown=/sbin/shutdown -h now") mode=Armed ;;
    esac
}

menu() {
    local data reason mode worker polled server name page
    server=$(sed -n 's/^UPS=//p' "$base/etc/client.conf" 2>/dev/null) || server=""
    name=$(setting name '[A-Za-z0-9][A-Za-z0-9 ._()/-]{0,39}') || name=""
    page=$(setting page 'https?://[A-Za-z0-9][A-Za-z0-9._:/?&=%#~-]{0,199}') || page=""
    polled=$(date '+%H:%M:%S')
    if [[ ! -x $base/nut/bin/upsc ]]; then
        reason="Client missing"
    elif [[ ! $server =~ '^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9.-]*(:[1-9][0-9]{0,4})?$' ]]; then
        reason="No UPS configured"
    elif [[ ! -x /usr/bin/timeout ]]; then
        reason="Timeout tool missing"
    elif ! data=$(timeout -k 1 6 "$base/nut/bin/upsc" -W 4 "$server" 2>/dev/null); then
        reason="No fresh data"
        data=""
    fi
    monitor || :
    # SwiftBar parses menu actions after a pipe. Only show text from the UPS that has no special characters.
    awk -v reason="$reason" -v mode="$mode" -v worker="$worker" -v polled="$polled" -v name="$name" -v page="$page" '
    # SwiftBar makes every row with a text color selectable. Keep only the footer links
    # selectable and use a heavier weight for the grey readings. Icons keep their colors.
    BEGIN {
        info="font=.AppleSystemUIFontDemi size=13"
        green="#087443,#51E390"
        amber="#995000,#FFBF54"
        red="#B21C28,#FF8080"
    }
    # SwiftBar has a tab stop every 100 points, so names must stay shorter than that.
    function row(name, value) { print name "\\t" value " | " info }
    function statusLine(symbol, text, tint) {
        print ":" symbol ":  " text " | symbolize=true sfsize=13 sfcolor=" tint " " info
    }
    $1 == "ups.mfr:" || $1 == "ups.model:" {
        text=$0
        sub(/^[^ ]+ /,"",text)
        if (text ~ /^[A-Za-z0-9][A-Za-z0-9 ._()\/-]*$/ && length(text) <= 40) about[$1]=text
    }
    $1 == "ups.status:" { statuses++; for (i=2; i<=NF; i++) flags[$i]=1 }
    $1 ~ /^(battery[.](charge|runtime)|ups[.]load|input[.]voltage):$/ && ++seen[$1] > 1 { duplicate=1 }
    NF == 2 && $2 ~ /^[0-9]{1,6}([.][0-9]{1,3})?$/ {
        if ($1 == "battery.charge:" && $2 <= 100) charge=sprintf("%.0f%%",$2)
        if ($1 == "battery.runtime:") runtime=sprintf("%dm %02ds",int($2/60),$2%60)
        if ($1 == "ups.load:") load=sprintf("%.0f%%",$2)
        if ($1 == "input.voltage:") voltage=sprintf("%.0f V",$2)
    }
    END {
        nut=reason ? "Unavailable" : "Received"
        if (flags["OB"]) state="On battery"
        else if (flags["OL"]) state=flags["CHRG"] ? "On mains · Charging" : "On mains"
        if (flags["FSD"]) alert="Forced shutdown"
        else if (flags["OFF"]) alert="Output off"
        else if (flags["LB"]) alert="UPS battery low"
        else if (flags["OVER"]) alert="Overload"
        else if (flags["RB"]) alert="Replace battery"
        else if (flags["ALARM"]) alert="UPS alarm"
        else if (flags["BYPASS"]) alert="Bypass"
        else if (flags["CAL"]) alert="Calibration"
        if (!reason && (statuses != 1 || duplicate || (flags["OL"] && flags["OB"]) || (!state && !alert))) {
            reason="Unknown state"
            alert=charge=runtime=load=voltage=""
        }
        # upsc can exit successfully after a partial reply. Check the fields our APC supplies.
        if (nut == "Received" && (reason || !charge || !runtime || !load || !voltage)) nut="Incomplete"
        if (alert) {
            # The warning must not hide the battery level, which matters most now.
            title=(alert == "UPS battery low" ? "UPS low" : alert)
            if (charge) title=title " · " charge
            if (flags["OB"] && runtime) title=title " · " runtime
            icon="exclamationmark.octagon.fill"
        }
        else if (reason) { title="UPS"; icon="questionmark.circle" }
        else if (flags["OB"]) {
            title=(charge ? charge : "Battery") (runtime ? " · " runtime : "")
            icon="bolt.slash.fill"
        } else {
            title=charge ? charge : "UPS"
            icon=flags["CHRG"] ? "bolt.fill" : "powerplug.fill"
        }
        checkLocal=(worker != "Running" || mode == "Unknown")
        if (!alert && (checkLocal || (nut == "Incomplete" && !reason))) icon="exclamationmark.triangle.fill"
        print title " | sfimage=" icon
        print "---"
        if (!name) {
            name=about["ups.model:"]
            if (name && about["ups.mfr:"] && index(name,about["ups.mfr:"]) != 1) name=about["ups.mfr:"] " " name
        }
        print (name ? name : "UPS") " | " info
        if (alert) statusLine("exclamationmark.octagon.fill",alert,red)
        if (reason) statusLine("questionmark.circle",reason,amber)
        else if (flags["OB"]) statusLine("bolt.slash.fill",state,amber)
        else if (state && alert) print state " | " info
        else if (state) statusLine("checkmark.circle.fill",state,green)
        print "---"
        row("Battery",charge ? charge : "—")
        row("Est. runtime",runtime ? runtime : "—")
        row("Load",load ? load : "—")
        row("Input voltage",voltage ? voltage : "—")
        print "---"
        row("NUT data",nut)
        row("Last poll",polled)
        row("Shutdown",mode)
        row("Monitor",worker)
        if (checkLocal) statusLine("exclamationmark.triangle.fill","Check local monitor",amber)
        print "---"
        if (page) print "Status and history | sfimage=gauge.with.dots.needle.67percent href=" page
    }' <<< "$data" || return 1

    # Embed the white-outlined 32 px PNG from favicon.svg for a single-file, offline icon.
    local acorn='iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAMAAABEpIrGAAAAkFBMVEVHcEz5+vrg4eT////Fyc7////////+/v67v8X////////y8/Sssbj////6+vr6+vv////5+fn4+PkcKTz///85RFT/tTQnNERFUmMzPEdwXDkivWJZSjifeTdjbHmUtknLlTbsqzV7g45VXmuQnaHFXyT7oC3ygyUppGEzXUY0il35bBtZvFZsdYHCuEBivFTxcnDsAAAAE3RSTlMA+/0N/B+LZv0+A/P9LbumTtLK+R6llwAAAatJREFUOMt9k+mWojAQhcliDIuonQpJIDDsoE73vP/bTdBmBHT6/inOud8JVZUbz3uKkHXdao/Qflm3IqiuEZkr2TMWrIEdSAm778pQSIH8AITjeEXeG+Dk+yeQBmVZRo9rP9g7A+4y4pqNLTqsRwhRpIRRQigjxOVC0Wk1QYxa5SwpvqUoWg5BzlgKo7X+BwjxGR6fBMNGyKU7SYfs2X/hfCU2+kS7uUHs+BdfiHDeOOPirfj8D0YfnVub3mXt4zg6AwfEVV5WiVOudT7VqswVf67KB5l8/XK6CIzFZfr6SiT4y2tIfmfZqIoJKNSY/UnSBnZbwERQYFxAZLIqb1AcbIBrAXQ6gUJxTQxm65t2jaUc5ARI4GmpV3F5ABaHbmHaLQjbslnFhYB2Q6YU7vMroGm1nMEJNWV/62poJ6CFuuvTKFwSH61NhpvBwIuCAza3oTIckWWeZJ4MnaRT4qjsbn0l8TKTQYylLZPBNnXd2KGvco3P5CVzDum7rk/KVEdwJNtQu9RK424qNw2HD//16QWnM0TaWk3h6L9/vZ4fA6UQH7z/68DYxv4LSVkvOtuhQ/0AAAAASUVORK5CYII='
    # SwiftBar replaces the preceding row while Option is held.
    local icon="image=$acorn width=16 height=16"
    print -r -- "macOS NUT shutdown | $icon"
    print -r -- "Project on GitHub | $icon alternate=true href=https://github.com/lukdz/macos-nut-shutdown"
}

if [[ $ZSH_EVAL_CONTEXT == toplevel ]]; then menu; fi
