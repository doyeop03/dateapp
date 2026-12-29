package com.catchapp.server;

import com.catchapp.server.entity.Registration;
import com.catchapp.server.entity.User;
import com.catchapp.server.repository.RegistrationRepository;
import com.catchapp.server.repository.UserRepository;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.transaction.annotation.Transactional;

import static org.assertj.core.api.Assertions.*;

@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:registrations;MODE=MySQL",
        "spring.datasource.username=sa", "spring.datasource.password=",
        "spring.jpa.hibernate.ddl-auto=create-drop"})
@Transactional
class RegistrationTests {
    @Autowired UserRepository users;
    @Autowired RegistrationRepository registrations;
    @Autowired EntityManager em;

    private Registration register(User owner, String source, String target) {
        return registrations.save(new Registration(owner, source.repeat(64), target.repeat(64),
                "스터디 친구", "010-****-0003"));
    }

    @Test
    void oneOwnerCanRegisterMultipleNonMembers() {
        User owner = users.save(new User("Park", "01000000001"));
        Long id = register(owner, "a", "b").getId();
        register(owner, "a", "c");
        em.flush();
        em.clear();
        Registration saved = registrations.findByIdAndOwnerId(id, owner.getId()).orElseThrow();
        assertThat(saved.getOwner().getId()).isEqualTo(owner.getId());
        assertThat(saved.getContactLabel()).isEqualTo("스터디 친구");
        assertThat(saved.getMaskedPhone()).isEqualTo("010-****-0003");
        assertThat(saved.getCreatedAt()).isNotNull();
        assertThat(saved.isRevealed()).isFalse();
        assertThat(users.count()).isOne();
    }

    @Test
    void differentOwnersCanRegisterSameTargetWithoutSharingRecords() {
        User a = users.save(new User("Park", "01000000001"));
        User b = users.save(new User("Kim", "01000000002"));
        Long id = register(a, "a", "c").getId();
        register(b, "b", "c");
        assertThat(registrations.findByIdAndOwnerId(id, b.getId())).isEmpty();
    }

    @Test
    void duplicateOwnerAndTargetBlocked() {
        User owner = users.save(new User("Park", "01000000001"));
        register(owner, "a", "c");
        assertThatThrownBy(() -> register(owner, "a", "c"))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void ownerMustExist() {
        User missing = em.getReference(User.class, 99999L);
        assertThatThrownBy(() -> register(missing, "a", "c"))
                .isInstanceOf(DataIntegrityViolationException.class);
    }
}
