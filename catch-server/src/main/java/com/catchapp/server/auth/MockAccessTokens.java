package com.catchapp.server.auth;

import java.time.Instant;
import javax.crypto.SecretKey;
import com.nimbusds.jose.jwk.source.ImmutableSecret;
import org.springframework.context.annotation.Profile;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.stereotype.Service;

@Service
@Profile("mock & !prod")
public class MockAccessTokens {
    private final JwtEncoder encoder;

    public MockAccessTokens(SecretKey key) {
        encoder = new NimbusJwtEncoder(new ImmutableSecret<>(key));
    }

    String issue(Long userId, Instant now) {
        var claims = JwtClaimsSet.builder()
                .issuer(SecurityConfig.ISSUER)
                .subject(userId.toString())
                .issuedAt(now)
                .expiresAt(now.plusSeconds(900))
                .build();
        var header = JwsHeader.with(MacAlgorithm.HS256).build();
        return encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
    }
}
