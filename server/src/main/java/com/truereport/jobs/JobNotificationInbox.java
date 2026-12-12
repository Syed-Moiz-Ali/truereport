package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.NotificationDto;
import com.truereport.jobs.api.WorkshopJobDtos.NotificationPageDto;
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

    @Transactional(readOnly = true)
    public NotificationPageDto listPage(
            CurrentUser caller, boolean unreadOnly, int page, int size) {
        requireMember(caller);
        String workshopId = caller.workshopId().toString();
        String userId = caller.userId().toString();
        int safePage = Math.max(0, page);
        int safeSize = Math.max(1, Math.min(size, 100));
        long total = store.countNotifications(workshopId, userId, unreadOnly);
        long unread = unreadOnly ? total : store.countNotifications(workshopId, userId, true);
        int totalPages = total == 0 ? 0 : (int) Math.ceil((double) total / safeSize);
        List<NotificationDto> items = store
                .notificationsPage(workshopId, userId, unreadOnly, safePage, safeSize)
                .stream()
                .map(JobNotificationInbox::dto)
                .toList();
        return new NotificationPageDto(items, safePage, safeSize, total, totalPages, unread);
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
