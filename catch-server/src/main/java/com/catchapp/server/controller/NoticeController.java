package com.catchapp.server.controller;

import com.catchapp.server.service.NoticeService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.*;
import org.springframework.context.annotation.Profile;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("mock & !prod")
@RequestMapping("/api/notifications")
public class NoticeController {
    private final NoticeService notices;
    public NoticeController(NoticeService notices) { this.notices=notices; }

    @GetMapping
    public NoticeService.Page list(Authentication auth,@RequestParam(defaultValue="20") int limit,
                                    @RequestParam(required=false) Long cursor,
                                    @RequestParam(defaultValue="false") boolean unreadOnly) {
        return notices.list(Long.parseLong(auth.getName()),limit,cursor,unreadOnly);
    }

    public record Read(@NotEmpty @Size(max=50) List<@NotNull @Positive Long> notificationIds) {}
    @PostMapping("/read")
    public Map<String,Integer> read(Authentication auth,@Valid @RequestBody Read body) {
        return Map.of("updatedCount",notices.read(Long.parseLong(auth.getName()),body.notificationIds()));
    }
}
