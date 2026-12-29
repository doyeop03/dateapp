package com.catchapp.server.auth;

import com.catchapp.server.entity.User;
import com.catchapp.server.repository.UserRepository;
import java.time.Instant;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ActiveProfiles("mock")
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:lifecycle;MODE=MySQL",
        "spring.datasource.username=sa", "spring.datasource.password="})
class RegistrationLifecycleTests {
    static final String URL = "/api/registrations";
    @Autowired WebApplicationContext context;
    @Autowired UserRepository users;
    @Autowired org.springframework.jdbc.core.JdbcTemplate db;
    @Autowired MockAccessTokens tokens;
    @Autowired ObjectMapper json;
    MockMvc http;

    @BeforeEach
    void setup() {
        http = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
    }

    String login(String name, String phone) {
        return "Bearer " + tokens.issue(users.save(new User(name, phone)).getId(), Instant.now());
    }

    @Test
    void authAndPagination() throws Exception {
        http.perform(get(URL)).andExpect(status().isUnauthorized());
        http.perform(post(URL + "/1/cancel")).andExpect(status().isUnauthorized());
        String auth = login("상우", "01000000003");
        String body = """
                {"requestId":"r1","contacts":[
                {"clientItemId":"a","contactLabel":"시은이","phone":"01000000002"},
                {"clientItemId":"b","contactLabel":"친구","phone":"01000000005"}]}
                """;
        http.perform(post(URL).header("Authorization", auth).contentType("application/json").content(body))
                .andExpect(status().isOk());
        String page = http.perform(get(URL).header("Authorization", auth).param("limit","1"))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].contactLabel").value("친구"))
                .andExpect(jsonPath("$.items[0].canCancel").value(true))
                .andReturn().getResponse().getContentAsString();
        String cursor = json.readTree(page).get("nextCursor").asString();
        http.perform(get(URL).header("Authorization", auth).param("cursor",cursor))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].maskedPhone").value("010-****-0002"))
                .andExpect(jsonPath("$.nextCursor").isEmpty());
        for (String query : new String[]{"limit=0","limit=51","cursor=bad"}) {
            http.perform(get(URL+"?"+query).header("Authorization", auth)).andExpect(status().isBadRequest());
        }
    }

    @Test
    void deletionAndRetryAfterNewRegistration() throws Exception {
        String auth = login("상우", "01000000006");
        String other = login("시은", "01000000002");
        String body = """
                {"requestId":"add","contacts":[{"clientItemId":"a","contactLabel":"시은이","phone":"01000000002"}]}
                """;
        String response = http.perform(post(URL).header("Authorization", auth)
                .contentType("application/json").content(body)).andReturn().getResponse().getContentAsString();
        long id = json.readTree(response).get("results").get(0).get("registrationId").asLong();
        String cancel = URL + "/" + id + "/cancel";
        String request = "{\"requestId\":\"withdraw\"}";
        http.perform(get(URL).header("Authorization", other)).andExpect(jsonPath("$.items").isEmpty());
        http.perform(post(cancel).header("Authorization", other).contentType("application/json").content(request))
                .andExpect(status().isNotFound());
        http.perform(post(cancel).header("Authorization", auth).contentType("application/json")
                .content("{\"requestId\":\"add\"}")).andExpect(status().isConflict());
        var retry = post(cancel).header("Authorization", auth).contentType("application/json").content(request);
        http.perform(retry).andExpect(jsonPath("$.success").value(true));
        http.perform(post(URL).header("Authorization", auth).contentType("application/json").content(body))
                .andExpect(jsonPath("$.results[0].registrationId").value(id));
        org.junit.jupiter.api.Assertions.assertEquals(0, db.queryForObject(
                "select count(*) from registrations where id=?", Integer.class, id));
        http.perform(get(URL).header("Authorization", auth)).andExpect(jsonPath("$.items").isEmpty());
        http.perform(post(URL).header("Authorization", auth).contentType("application/json")
                .content(body.replace("add","again").replace("시은이","시은")))
                .andExpect(jsonPath("$.results[0].registrationId").value(org.hamcrest.Matchers.greaterThan((int) id)));
        http.perform(retry).andExpect(jsonPath("$.success").value(true));
        http.perform(get(URL).header("Authorization", auth))
                .andExpect(jsonPath("$.items[0].contactLabel").value("시은"));
    }
}
