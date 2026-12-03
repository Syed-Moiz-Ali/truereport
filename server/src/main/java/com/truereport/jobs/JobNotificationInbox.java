package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.NotificationDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.time.InstantTimes;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/** One recipient-scoped inbox for workshop admins and technicians. */
@Service
public class JobNotificationInbox {
    private final PlatformJobStore store;

    public JobNotificationInbox(PlatformJobStore store) {
        this.store = store;
    }

    @Transactional(readOnly = true)
    public List<NotificationDto> list(CurrentUser caller, boolean unreadOnly) {
        requireMember(caller);
        return store
                .notifications(
                        caller.workshopId().toString(), caller.userId().toString(), unreadOnly)
                .stream()
                .map(JobNotificationInbox::dto)
                .toList();
    }

    @Transactional
    public NotificationDto read(CurrentUser caller, String id) {
        requireMember(caller);
        var row =
                store.notification(caller.workshopId().toString(), caller.userId().toString(), id)
                        .orElseThrow(ApiException::notFound);
        store.markNotificationRead(row.id());
        return dto(store.notification(row.workshopId(), row.userId(), id).orElseThrow());
    }

    private static void requireMember(CurrentUser caller) {
        if (caller.workshopId() == null || !(caller.isWorkshopAdmin() || caller.isTechnician()))
            throw ApiException.forbidden();
    }

    private static NotificationDto dto(PlatformJobStore.NotificationRow row) {
        return new NotificationDto(
                row.id(),
                row.type(),
                row.payloadJson(),
                InstantTimes.formatUtc(row.readAt()),
                InstantTimes.formatUtc(row.createdAt()));
    }
}
