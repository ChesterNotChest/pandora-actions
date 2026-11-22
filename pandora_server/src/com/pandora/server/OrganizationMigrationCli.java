package com.pandora.server;
import org.flywaydb.core.Flyway;
/** Offline launcher: no Spring context, HTTP listener or bootstrap accounts. */
public final class OrganizationMigrationCli {
    private OrganizationMigrationCli(){}
    public static void main(String[] args) throws java.sql.SQLException {
        if(args.length!=1||(!args[0].equals("baseline")&&!args[0].equals("migrate")))throw new IllegalArgumentException("Expected baseline or migrate");
        String host=required("DB_HOST"),database=required("DB_NAME");
        if(!host.matches("[A-Za-z0-9_.-]+")||!database.matches("[A-Za-z0-9_]+"))throw new IllegalArgumentException("Invalid DB host/name");
        String port=System.getenv().getOrDefault("DB_PORT","3306");if(!port.matches("[0-9]{1,5}"))throw new IllegalArgumentException("Invalid DB port");
        String url="jdbc:mysql://"+host+":"+port+"/"+database+"?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=PREFERRED&allowPublicKeyRetrieval=true";
        String user=required("DB_USER"),password=requiredPassword();
        var config=Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration");
        if(args[0].equals("baseline")) {
            try(var c=java.sql.DriverManager.getConnection(url,user,password);var statement=c.createStatement()) {
                boolean history;
                try(var rows=statement.executeQuery("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='flyway_schema_history'")) {rows.next();history=rows.getInt(1)==1;}
                if(history) {
                    // Skip the V48 launcher after the additive stage, including interrupted V52.
                    // Never repair a failed Flyway row automatically.
                    try(var rows=statement.executeQuery("SELECT COUNT(*) FROM flyway_schema_history WHERE version='48' AND success=TRUE")) {rows.next();if(rows.getInt(1)==1)return;}
                } else {
                    try(var rows=statement.executeQuery("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE()")) {
                        rows.next();if(rows.getInt(1)!=0)throw new IllegalStateException("Nonempty database without Flyway history; operator reconciliation required");
                    }
                }
            }
            config.target("48");
        }
        config.load().migrate();
    }
    private static String required(String name){String v=System.getenv(name);if(v==null||v.isBlank())throw new IllegalStateException(name+" must be configured");return v;}
    private static String requiredPassword(){String v=System.getenv("DB_PASSWORD");if(v==null)throw new IllegalStateException("DB_PASSWORD must be configured");return v;}
}
