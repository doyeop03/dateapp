package com.catchapp.server.service;

import javax.sql.DataSource;
import java.sql.SQLException;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/** 로컬 mock의 기존 취소 행이 매칭 후보로 다시 읽히기 전에 정리한다. */
@Component
@Profile("mock & !prod")
public class RegistrationMigration {
    public RegistrationMigration(DataSource dataSource) throws SQLException {
        try (var connection = dataSource.getConnection()) {
            var metadata = connection.getMetaData();
            if (!"MySQL".equals(metadata.getDatabaseProductName())) return;
            try (var columns = metadata.getColumns(connection.getCatalog(), null, "registrations", "withdrawn_at")) {
                if (!columns.next()) return;
            }
            if (!"catch_db".equals(connection.getCatalog())) {
                throw new IllegalStateException("Legacy registrations require migration before startup");
            }
            try (var statement = connection.createStatement()) {
                statement.executeUpdate("DELETE FROM registrations WHERE withdrawn_at IS NOT NULL");
                statement.executeUpdate("ALTER TABLE registrations DROP COLUMN withdrawn_at");
            }
        }
    }
}
