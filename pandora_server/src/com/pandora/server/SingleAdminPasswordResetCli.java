package com.pandora.server;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.UserModule.PasswordPolicy;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Arrays;

/** Consumes the migration's pending reset on an explicitly selected database. */
public final class SingleAdminPasswordResetCli {
    private SingleAdminPasswordResetCli() {}

    public static void main(String[] args) throws SQLException {
        if (args.length != 0 || System.console() == null) {
            throw new IllegalStateException("Run interactively without arguments");
        }
        String host = required("DB_HOST");
        String database = required("DB_NAME");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        if (!host.matches("[A-Za-z0-9_.-]+")
                || !database.matches("[A-Za-z0-9_]+") || !port.matches("[0-9]{1,5}")) {
            throw new IllegalArgumentException("Invalid database address");
        }
        String databasePassword = System.getenv("DB_PASSWORD");
        if (databasePassword == null) throw new IllegalStateException("DB_PASSWORD must be configured");

        char[] entered = System.console().readPassword("Temporary password: ");
        if (entered == null) throw new IllegalStateException("Password input cancelled");
        try {
            String password = new String(entered);
            PasswordPolicy.requireAcceptable(password);
            String hash = UserRepository.PASSWORD_ENCODER.encode(password);
            String url = "jdbc:mysql://" + host + ":" + port + "/" + database
                    + "?characterEncoding=UTF-8&sslMode=REQUIRED&connectionTimeZone=UTC";
            try (var connection = DriverManager.getConnection(url, required("DB_USER"), databasePassword)) {
                String username = reset(connection, hash);
                System.out.println(username == null ? "No pending administrator reset" : "Account: " + username);
            }
        } finally {
            Arrays.fill(entered, '\0');
        }
    }

    static String reset(Connection connection, String hash) throws SQLException {
        connection.setAutoCommit(false);
        try {
            long userId;
            String username;
            try (var lock = connection.prepareStatement("""
                    SELECT r.user_id, u.username, u.position_name
                    FROM admin_bootstrap_password_reset r
                    JOIN app_user u ON u.user_id = r.user_id
                    WHERE r.consumed_at IS NULL
                    FOR UPDATE
                    """); var rows = lock.executeQuery()) {
                if (!rows.next()) {
                    connection.commit();
                    return null;
                }
                userId = rows.getLong(1);
                username = rows.getString(2);
                if (!"管理员".equals(rows.getString(3)) || rows.next()) {
                    throw new SQLException("Pending reset does not identify one current administrator");
                }
            }
            try (var update = connection.prepareStatement(
                    "UPDATE app_user SET password_hash = ? WHERE user_id = ?")) {
                update.setString(1, hash);
                update.setLong(2, userId);
                update.executeUpdate();
            }
            try (var revoke = connection.prepareStatement(
                    "UPDATE auth_session SET revoked = TRUE WHERE user_id = ? AND revoked = FALSE")) {
                revoke.setLong(1, userId);
                revoke.executeUpdate();
            }
            try (var consume = connection.prepareStatement("""
                    UPDATE admin_bootstrap_password_reset
                    SET consumed_at = UTC_TIMESTAMP(3)
                    WHERE user_id = ? AND consumed_at IS NULL
                    """)) {
                consume.setLong(1, userId);
                if (consume.executeUpdate() != 1) throw new SQLException("Pending reset changed");
            }
            connection.commit();
            return username;
        } catch (SQLException | RuntimeException failure) {
            connection.rollback();
            throw failure;
        }
    }

    private static String required(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) throw new IllegalStateException(name + " must be configured");
        return value;
    }
}
