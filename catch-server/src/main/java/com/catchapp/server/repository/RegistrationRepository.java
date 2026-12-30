package com.catchapp.server.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;
import com.catchapp.server.entity.Registration;

public interface RegistrationRepository extends Repository<Registration, Long> {
    Optional<Registration> findByOwnerIdAndRevealedMatchId(Long ownerId, String matchId);
    void delete(Registration registration);
    Registration save(Registration registration);
    Optional<Registration> findByOwnerIdAndTargetPhoneToken(Long ownerId, String targetPhoneToken);
    Optional<Registration> findByIdAndOwnerId(Long id, Long ownerId);
    List<Registration> findByOwnerIdAndRevealedMatchIdIsNullAndIdLessThanOrderByIdDesc(
            Long ownerId, Long beforeId, Pageable page);
}
