#!/usr/bin/env bash
#
# Runs once, as root, against the disposable network-isolated MySQL of one capture
# (docker-entrypoint-initdb.d executes it on the first initialisation of an empty
# data volume). It is sourced by the entrypoint, so it must not change shell state.
#
# Two separate concerns, both scoped to the test instance only:
#
#   1. The five Performance Schema consumers and the statement/transaction TIMED
#      instruments are enabled on the final server's command line in compose.yaml.
#      They cannot be enabled here: docker-entrypoint runs init scripts against a
#      temporary server and then restarts, which resets setup_consumers. Root still
#      only touches this disposable test instance.
#   2. A dedicated read-only collection account is created. It receives SELECT on
#      the individual Performance Schema tables the sampler reads, plus PROCESS for
#      InnoDB status. It receives no DML and no DDL, so collection cannot alter the
#      workload it measures.
#
# The root password is the random one the entrypoint generated for this run; it is
# never written to evidence.

# Password arrives through the compose environment; the account is created here
# because a plain .sql initialiser cannot interpolate it.
mysql --protocol=socket -uroot -p"${MYSQL_ROOT_PASSWORD}" \
  -e "CREATE USER IF NOT EXISTS 'collector'@'%' IDENTIFIED BY '${COLLECTOR_PASSWORD}'"

for table in events_statements_summary_by_digest events_statements_history_long \
             events_transactions_history_long events_statements_current \
             events_transactions_current data_lock_waits threads \
             setup_consumers setup_instruments table_io_waits_summary_by_table; do
  mysql --protocol=socket -uroot -p"${MYSQL_ROOT_PASSWORD}" \
    -e "GRANT SELECT ON performance_schema.${table} TO 'collector'@'%'"
done

mysql --protocol=socket -uroot -p"${MYSQL_ROOT_PASSWORD}" \
  -e "GRANT PROCESS ON *.* TO 'collector'@'%'"
