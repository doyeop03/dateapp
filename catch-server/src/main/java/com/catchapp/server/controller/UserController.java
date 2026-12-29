package com.catchapp.server.controller;

import com.catchapp.server.dto.NameUpdateRequest;
import com.catchapp.server.dto.UserResponse;
import com.catchapp.server.service.UserService;
import jakarta.validation.Valid;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/users/me")
public class UserController {
    private final UserService users;

    public UserController(UserService users) {
        this.users = users;
    }

    @GetMapping
    public UserResponse me(Authentication authentication) {
        Long userId = Long.valueOf(authentication.getName());
        return users.getUser(userId);
    }

    @PatchMapping("/name")
    public UserResponse updateName(Authentication authentication,
                                   @Valid @RequestBody NameUpdateRequest request) {
        Long userId = Long.valueOf(authentication.getName());
        return users.updateName(userId, request);
    }
}
