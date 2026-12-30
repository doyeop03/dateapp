package com.catchapp.server.controller;

import com.catchapp.server.service.MatchService;
import org.springframework.context.annotation.Profile;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("mock & !prod")
public class MatchController {
    private final MatchService matches;
    public MatchController(MatchService matches) { this.matches = matches; }

    public record RevealRequest(@jakarta.validation.constraints.NotBlank
                                @jakarta.validation.constraints.Size(max=100) String requestId) {}

    @PostMapping("/api/matches/{id}/reveal")
    public MatchService.Card reveal(Authentication auth, @PathVariable String id,
                                    @jakarta.validation.Valid @RequestBody RevealRequest body) {
        return matches.reveal(Long.parseLong(auth.getName()), id, body.requestId());
    }

    @ExceptionHandler(com.catchapp.server.service.RegistrationService.RegistrationNotFound.class)
    @ResponseStatus(org.springframework.http.HttpStatus.NOT_FOUND)
    public java.util.Map<String,String> missing() { return java.util.Map.of("code","NOT_FOUND"); }

    @ExceptionHandler(com.catchapp.server.service.RegistrationService.RequestConflict.class)
    @ResponseStatus(org.springframework.http.HttpStatus.CONFLICT)
    public java.util.Map<String,String> conflict() { return java.util.Map.of("code","CONFLICT"); }

    @GetMapping("/api/matches")
    public java.util.Map<String, Object> list(Authentication auth) {
        return java.util.Map.of("items", matches.cards(Long.parseLong(auth.getName())));
    }
}
