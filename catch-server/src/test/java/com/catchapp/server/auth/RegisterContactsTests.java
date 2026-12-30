package com.catchapp.server.auth;

import java.time.Instant;
import com.catchapp.server.entity.User;
import com.catchapp.server.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ActiveProfiles("mock")
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:contacts;MODE=MySQL",
        "spring.datasource.username=sa", "spring.datasource.password="})
class RegisterContactsTests {
    @Autowired WebApplicationContext context;
    @Autowired UserRepository users;
    @Autowired MockAccessTokens tokens;
    @Autowired JdbcTemplate db;

    @Test
    void privateBatchAndRetry() throws Exception {
        var http = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
        String url = "/api/registrations";
        String body = """
                {"requestId":"r1","contacts":[
                {"clientItemId":"a","contactLabel":"시은이","phone":"+82 10 0000 0002"},
                {"clientItemId":"b","contactLabel":"중복","phone":"01000000002"},
                {"clientItemId":"c","contactLabel":"나","phone":"01000000003"},
                {"clientItemId":"d","contactLabel":"오류","phone":"123"}]}
                """;
        http.perform(post(url)).andExpect(status().isUnauthorized());
        var owner = users.save(new User("상우", "01000000003"));
        String auth = "Bearer " + tokens.issue(owner.getId(), Instant.now());
        var request = post(url).header("Authorization", auth).contentType("application/json").content(body);
        String response = http.perform(request).andExpect(status().isOk())
                .andExpect(jsonPath("$.results[0].outcome").value("ACCEPTED"))
                .andExpect(jsonPath("$.results[0].registrationId").isNumber())
                .andExpect(jsonPath("$.results[1].outcome").value("DUPLICATE"))
                .andExpect(jsonPath("$.results[2].outcome").value("SELF_REGISTRATION"))
                .andExpect(jsonPath("$.results[3].outcome").value("INVALID_PHONE"))
                .andReturn().getResponse().getContentAsString();
        assertThat(response).doesNotContain("phone", "token", "01000000002", "시은이");
        http.perform(request).andExpect(content().string(response));
        http.perform(request.content(body.replace("시은이", "변경"))).andExpect(status().isConflict());
        http.perform(request.content(body.replace("시은이", " "))).andExpect(status().isBadRequest());
        assertThat(db.queryForObject("select masked_phone from registrations", String.class))
                .isEqualTo("010-****-0002");
        assertThat(db.queryForObject("select target_phone_token from registrations", String.class))
                .matches("[0-9a-f]{64}");
        var other = users.save(new User("다른 회원", "01000000001"));
        http.perform(post(url).header("Authorization", "Bearer " + tokens.issue(other.getId(), Instant.now()))
                .contentType("application/json").content(body)).andExpect(status().isOk())
                .andExpect(jsonPath("$.results[0].outcome").value("ACCEPTED"));
    }
}
