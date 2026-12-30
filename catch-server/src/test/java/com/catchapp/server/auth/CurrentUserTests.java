package com.catchapp.server.auth;

import java.time.Instant;

import com.catchapp.server.entity.User;
import com.catchapp.server.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ActiveProfiles("mock")
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:me",
        "spring.datasource.username=sa", "spring.datasource.password=",
        "spring.jpa.hibernate.ddl-auto=create-drop"})
class CurrentUserTests {
    @Autowired WebApplicationContext context;
    @Autowired UserRepository users;
    @Autowired MockAccessTokens tokens;
    MockMvc http;

    @BeforeEach
    void setup() {
        http = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
        users.deleteAll();
    }

    @Test
    void requiresLogin() throws Exception {
        http.perform(get("/api/users/me")).andExpect(status().isUnauthorized());
        http.perform(patch("/api/users/me/name")).andExpect(status().isUnauthorized());
    }

    @Test
    void onlyChangesTokenOwner() throws Exception {
        User me = users.save(new User("Park", "01000000001"));
        me.acceptTerms("mock-v1");
        var joined = me.getJoinedAt();
        me.acceptTerms("mock-v2");
        assertThat(me.getJoinedAt()).isEqualTo(joined);
        users.save(me);
        User other = users.save(new User("Kim", "01000000002"));
        String auth = "Bearer " + tokens.issue(me.getId(), Instant.now());
        http.perform(get("/api/users/me").header("Authorization", auth)
                        .param("id", other.getId().toString()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(me.getId()))
                .andExpect(jsonPath("$.joinedAt").isNotEmpty())
                .andExpect(jsonPath("$.phoneNumber").value("01000000001"));

        http.perform(patch("/api/users/me/name").header("Authorization", auth)
                        .contentType("application/json").content("{\"name\":\"  Lee  \"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.name").value("Lee"));
        assertThat(users.findById(me.getId()).orElseThrow().getName()).isEqualTo("Lee");
        http.perform(get("/api/users/me").header("Authorization", auth))
                .andExpect(jsonPath("$.name").value("Lee"))
                .andExpect(jsonPath("$.joinedAt").isNotEmpty());
        assertThat(users.findById(other.getId()).orElseThrow().getName()).isEqualTo("Kim");
    }

    @Test
    void rejectsInvalidNamesAndDeletedUser() throws Exception {
        User me = users.save(new User("Park", "01000000001"));
        String auth = "Bearer " + tokens.issue(me.getId(), Instant.now());
        for (String name : new String[]{"   ", "a".repeat(31)}) {
            http.perform(patch("/api/users/me/name").header("Authorization", auth)
                            .contentType("application/json").content("{\"name\":\"" + name + "\"}"))
                    .andExpect(status().isBadRequest());
        }
        assertThat(users.findById(me.getId()).orElseThrow().getName()).isEqualTo("Park");
        users.delete(me);
        http.perform(get("/api/users/me").header("Authorization", auth))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NOT_FOUND"));
    }
}
