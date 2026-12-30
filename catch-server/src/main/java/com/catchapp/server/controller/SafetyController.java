package com.catchapp.server.controller;

import com.catchapp.server.service.SafetyService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.*;
import org.springframework.context.annotation.Profile;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("mock & !prod")
@RequestMapping("/api")
public class SafetyController {
    private final SafetyService safety;
    public SafetyController(SafetyService safety) { this.safety=safety; }
    public record Request(@NotBlank @Size(max=100) String requestId) {}
    public record Phone(@NotBlank @Size(max=100) String requestId,@NotBlank @Size(max=40) String phone) {}
    public record Report(@NotBlank @Size(max=100) String requestId,@NotBlank String reasonCode,
                         @Size(max=1000) String details,@Size(max=20) List<@NotNull @Positive Long> messageIds) {}
    private long viewer(Authentication auth) { return Long.parseLong(auth.getName()); }

    @PostMapping("/rooms/{roomId}/leave")
    public Map<String,Boolean> leave(Authentication auth, @PathVariable String roomId,
                                     @Valid @RequestBody Request body) {
        safety.leave(viewer(auth),roomId,body.requestId());
        return Map.of("success",true);
    }

    @GetMapping("/blocks")
    public SafetyService.Page list(Authentication auth,@RequestParam(required=false) Long cursor,
                                   @RequestParam(defaultValue="20") int limit) {
        return safety.list(viewer(auth),cursor,limit);
    }
    @PostMapping("/blocks")
    public Map<String,String> block(Authentication auth,@Valid @RequestBody Phone body) {
        return Map.of("blockId",safety.blockNumber(viewer(auth),body.phone(),body.requestId()));
    }
    @PostMapping("/matches/{id}/block")
    public Map<String,String> blockMatch(Authentication auth,@PathVariable String id,@Valid @RequestBody Request body) {
        return Map.of("blockId",safety.blockMatch(viewer(auth),id,body.requestId()));
    }
    @PostMapping("/blocks/{id}/unblock")
    public Map<String,Boolean> unblock(Authentication auth,@PathVariable long id,@Valid @RequestBody Request body) {
        safety.unblock(viewer(auth),id,body.requestId());
        return Map.of("success",true);
    }
    @PostMapping("/matches/{id}/report")
    public Map<String,String> report(Authentication auth,@PathVariable String id,@Valid @RequestBody Report body) {
        return Map.of("reportId",safety.report(viewer(auth),id,body.requestId(),body.reasonCode(),body.details(),body.messageIds()));
    }
}
