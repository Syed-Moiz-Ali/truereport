package com.truereport.push;

/**
 * M5-07: short OS-banner text for a push. The notification inbox stays the
 * authoritative, fully localised content - a push is only a nudge with a deep
 * link, and the server does not know the recipient's language at send time, so
 * this is deliberately minimal English with the job reference. The data map
 * carries the type and ids the client uses to localise and navigate.
 */
final class PushMessages {

    static final String TITLE = "TrueReport";

    private PushMessages() {
    }

    static String body(String type, String reference) {
        String label = switch (type == null ? "" : type) {
            case "JOB_ASSIGNED", "JOB_REASSIGNED" -> "New job assignment";
            case "JOB_UNASSIGNED" -> "Job unassigned";
            case "JOB_CREATED_BY_TECHNICIAN" -> "New job created by a technician";
            case "JOB_COMPLETED" -> "Inspection completed";
            case "JOB_APPROVED" -> "Report approved";
            case "JOB_REJECTED" -> "Report rejected";
            case "JOB_REOPENED" -> "Job reopened";
            case "JOB_CLOSED" -> "Job closed";
            case "JOB_CANCELLED" -> "Job cancelled";
            case "JOB_RESCHEDULED" -> "Job rescheduled";
            case "JOB_PUBLISHED" -> "Report published";
            case "ASSIGNMENT_ACCEPTED" -> "Assignment accepted";
            case "ASSIGNMENT_DECLINED" -> "Assignment declined";
            default -> "Job update";
        };
        return reference == null || reference.isBlank() ? label : label + ": " + reference;
    }
}
