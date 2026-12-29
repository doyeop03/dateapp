package com.catchapp.server.service;

import java.util.List;
import jakarta.validation.Valid;
import org.springframework.validation.annotation.Validated;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.catchapp.server.dto.NameUpdateRequest;
import com.catchapp.server.dto.UserRequest;
import com.catchapp.server.dto.UserResponse;
import com.catchapp.server.entity.User;
import com.catchapp.server.exception.DuplicatePhoneNumberException;
import com.catchapp.server.exception.UserNotFoundException;
import com.catchapp.server.repository.UserRepository;

@Service
@Validated
public class UserService {

    private final UserRepository userRepository;

    public UserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    private User findUserById(Long id) {
        return userRepository.findById(id)
                .orElseThrow(() -> new UserNotFoundException(id));
    }

    public UserResponse createUser(@Valid UserRequest request) {

        if (userRepository.existsByPhoneNumber(request.phoneNumber())) {
            throw new DuplicatePhoneNumberException();
        }

        User user = new User(
                request.name(),
                request.phoneNumber());

        User savedUser = userRepository.save(user);
        return UserResponse.from(savedUser);
    }

    public UserResponse getUser(Long id) {

        User user = findUserById(id);

        return UserResponse.from(user);
    }

    public List<UserResponse> getUsers() {
        return userRepository.findAll()
                .stream()
                .map(UserResponse::from)
                .toList();
    }

    @Transactional
    public UserResponse updateName(
            Long id,
            NameUpdateRequest request) {
        User user = findUserById(id);

        user.changeName(request.name());

        return UserResponse.from(user);
    }

    @Transactional
    public void deleteUser(Long id) {
        User user = findUserById(id);
        userRepository.delete(user);
    }

}