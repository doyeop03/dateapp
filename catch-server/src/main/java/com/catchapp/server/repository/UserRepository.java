package com.catchapp.server.repository;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.catchapp.server.entity.User;

public interface UserRepository extends JpaRepository<User, Long> {
    boolean existsByPhoneNumber(String phoneNumber);
    Optional<User> findByPhoneNumber(String phoneNumber);

}