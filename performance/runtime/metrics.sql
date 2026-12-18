-- Only the disposable, network-isolated MySQL instance loads this file.
GRANT SELECT ON performance_schema.table_io_waits_summary_by_table TO 'fixture'@'%';
