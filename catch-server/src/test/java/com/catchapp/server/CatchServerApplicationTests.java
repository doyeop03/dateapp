package com.catchapp.server;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:catchtest",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.jpa.hibernate.ddl-auto=create-drop"
})
class CatchServerApplicationTests {

    @Value("${local.server.port}")
    int port;

    private HttpResponse<String> request(String method, String path) throws Exception {
        var uri = URI.create("http://localhost:" + port + path);
        var request = HttpRequest.newBuilder(uri)
                .method(method, HttpRequest.BodyPublishers.noBody()).build();
        return HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.ofString());
    }

    @Test
    void healthReturnsOnlyStatus() throws Exception {
        var response = request("GET", "/api/health");
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).isEqualTo("{\"status\":\"UP\"}");
    }

    @ParameterizedTest
    @CsvSource({"POST,/api/auth/phone/signup", "POST,/api/auth/phone/request", "POST,/api/auth/phone/verify"})
    void mockEndpointsAreDisabled(String method, String path) throws Exception {
        assertThat(request(method, path).statusCode()).isEqualTo(404);
    }

    @Test
    void anonymousRequestsNeedAuthentication() throws Exception {
        assertThat(request("GET", "/api/auth/session").statusCode()).isEqualTo(401);
    }
}
