package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import com.fasterxml.jackson.annotation.JsonSetter;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.services.shared.BusinessException;
import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

public final class CustomerImportDtos {
    private CustomerImportDtos() {}

    public record CustomerImportRequest(List<CustomerImportRow> rows) {}

    public record CustomerImportRow(Integer row, Long sourceOrderAt,
                                    CustomerImportFields customer, Long expectedCustomerId,
                                    Instant expectedCustomerUpdatedAt) {}

    public static final class CustomerImportFields {
        public String name;
        public CustomerType customerType;
        public LocalDate membershipExpiresOn;
        public String benefitsReturnedAmount;
        public Integer activityParticipationCount;
        public Integer noWinCount;
        private String notes;
        private boolean notesPresent;

        public String getNotes() { return notes; }

        @JsonSetter("notes")
        public void setNotes(String value) {
            notesPresent = true;
            notes = value;
        }

        @Schema(hidden = true)
        public boolean hasNotes() { return notesPresent; }

        @JsonAnySetter
        public void rejectUnknownField(String field, Object value) {
            throw BusinessException.invalid(field, "该字段不属于导入范围");
        }
    }

    public enum ImportStatus { CREATE, UPDATE, SKIP, CONFLICT }

    public record CustomerImportExisting(CustomerType customerType, String notes,
                                         LocalDate membershipExpiresOn, Long sourceOrderAt,
                                         Instant updatedAt) {}
    public record CustomerImportPreviewRow(int row, ImportStatus status, Long matchedCustomerId,
                                           CustomerImportExisting existing, Map<String, String> errors) {}
    public record CustomerImportPreviewSummary(int create, int update, int skip, int conflict) {}
    public record CustomerImportPreview(List<CustomerImportPreviewRow> rows,
                                        CustomerImportPreviewSummary summary) {}
    public record CustomerImportSkippedRow(int row, String name, String reason) {}
    public record CustomerImportResult(int created, int updated, int skipped,
                                       List<CustomerImportSkippedRow> skippedRows,
                                       List<String> errors) {}
}
