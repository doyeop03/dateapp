package com.catchapp.server.phone;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.util.Base64;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import static java.nio.charset.StandardCharsets.UTF_8;

@Component
@Profile("mock & !prod")
public class PhoneTokens {
    private final SecretKeySpec key;

    public PhoneTokens(@Value("${sig.phone-key:}") String configured) throws IOException {
        String encoded = configured.isBlank() ? Files.readString(Path.of(".sig-phone-key")).strip() : configured;
        byte[] bytes = Base64.getDecoder().decode(encoded);
        if (bytes.length != 32) throw new IllegalStateException("Expected a 32-byte phone key");
        key = new SecretKeySpec(bytes, "HmacSHA256");
    }

    public String forPhone(String normalized) {
        return sign("phone:" + normalized);
    }

    public String sign(String input) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(key);
            return HexFormat.of().formatHex(mac.doFinal(input.getBytes(UTF_8)));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }
}
