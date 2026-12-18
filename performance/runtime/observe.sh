#!/usr/bin/env bash
set -eu
export LC_ALL=C TZ=UTC
{
  date -u -Iseconds
  uname -srmo
  grep MemTotal /proc/meminfo
  head -1 /sys/fs/cgroup/{cpu.max,memory.max}
  grep -m1 'model name' /proc/cpuinfo
  tr '\0' ' ' </proc/1/cmdline
  echo
  jcmd 1 VM.version
  jcmd 1 VM.flags
  jstat -gc 1
  ss -lnt 'sport = :8080'
  sha256sum /server.jar
} > /out/preflight.txt
test -s /out/gc.log
pidstat -rud -h -H -p 1 5 > /out/pidstat.txt &
pidstat_pid=$!
vmstat -t 5 > /out/vmstat.txt &
vmstat_pid=$!
trap 'kill "$pidstat_pid" "$vmstat_pid" || true' EXIT
java --add-modules jdk.attach /probe/Probe.java
