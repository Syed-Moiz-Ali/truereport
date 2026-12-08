package com.truereport.technician.api;

import com.truereport.jobs.JobNotificationInbox;
import com.truereport.jobs.api.WorkshopJobDtos.NotificationDto;
import com.truereport.jobs.api.WorkshopJobDtos.NotificationPageDto;
import com.truereport.shared.security.CurrentUserService;

import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/v1/technician/notifications")
@PreAuthorize("hasRole('TECHNICIAN')")
public class TechnicianNotificationController {
    private final JobNotificationInbox inbox;
    private final CurrentUserService users;

    public TechnicianNotificationController(JobNotificationInbox inbox, CurrentUserService users) {
        this.inbox = inbox;
        this.users = users;
    }

    @GetMapping
    public List<NotificationDto> list(
            JwtAuthenticationToken auth, @RequestParam(defaultValue = "false") boolean unreadOnly) {
        return inbox.list(users.require(auth), unreadOnly);
    }

    @GetMapping("/paged")
    public NotificationPageDto listPaged(
            JwtAuthenticationToken auth,
            @RequestParam(defaultValue = "false") boolean unreadOnly,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "25") int size) {
        return inbox.listPage(users.require(auth), unreadOnly, page, size);
    }

    @PostMapping("/{id}/read")
    public NotificationDto read(JwtAuthenticationToken auth, @PathVariable String id) {
        return inbox.read(users.require(auth), id);
    }
}
