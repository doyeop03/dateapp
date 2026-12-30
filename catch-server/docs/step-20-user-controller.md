# STEP 21 이전 회원 CRUD 실습

인증 없이 회원 정보를 조회하고 변경하던 학습용 예제다. 실행 경로에서 제외했다.

~~~java
package com.catchapp.server.controller;

import java.util.List;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.catchapp.server.dto.NameUpdateRequest;
import com.catchapp.server.dto.UserRequest;
import com.catchapp.server.dto.UserResponse;
import com.catchapp.server.service.UserService;

import jakarta.validation.Valid;

@RestController
public class UserController {

    private final UserService userService;

    public UserController(UserService userService) {
        this.userService = userService;
    }

    @GetMapping("/users")
    public List<UserResponse> getUsers() {
        return userService.getUsers();
    }

    @GetMapping("/users/{id}")
    public UserResponse getUser(@PathVariable Long id) {
        return userService.getUser(id);
    }

    @PostMapping("/users")
    @ResponseStatus(HttpStatus.CREATED)
    public UserResponse createUser(
        @Valid @RequestBody UserRequest request) {
        return userService.createUser(request);
    }

    @PatchMapping("/users/{id}/name")
    public UserResponse updateName(
            @PathVariable Long id,
            @Valid @RequestBody NameUpdateRequest request) {
        return userService.updateName(id, request);
    }

    @DeleteMapping("/users/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteUser(@PathVariable Long id) {
        userService.deleteUser(id);
    }

}
~~~
