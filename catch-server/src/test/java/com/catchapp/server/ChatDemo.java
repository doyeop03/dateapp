package com.catchapp.server;

import com.catchapp.server.dto.RegisterContacts;
import com.catchapp.server.entity.User;
import com.catchapp.server.repository.UserRepository;
import com.catchapp.server.service.*;
import java.util.List;
import org.springframework.boot.SpringApplication;

public class ChatDemo {
    public static void main(String[] args) {
        var app = SpringApplication.run(CatchServerApplication.class,
                "--spring.profiles.active=mock", "--server.address="+System.getenv().getOrDefault("SIG_DEMO_HOST","127.0.0.1"), "--server.port="+Integer.parseInt(System.getenv().getOrDefault("SIG_DEMO_PORT","8083")),
                "--spring.datasource.url=jdbc:h2:mem:chatdemo;MODE=MySQL",
                "--spring.datasource.username=sa", "--spring.datasource.password=",
                "--spring.jpa.hibernate.ddl-auto=update","--spring.jpa.show-sql=false");
        var users = app.getBean(UserRepository.class);
        var registrations = app.getBean(RegistrationService.class);
        var matches = app.getBean(MatchService.class);
        var a = account(users,"상우","01000000002");
        var b = account(users,"시은","01000000003");
        registrations.register(a.getId(), request("시은이",b));
        registrations.register(b.getId(), request("상우",a));
        String match = matches.cards(a.getId()).getFirst().matchId();
        matches.reveal(a.getId(), match, "demo-open");
        matches.reveal(b.getId(), match, "demo-open");
        System.out.println("SIG_CHAT_READY");
    }

    static User account(UserRepository users, String name, String phone) {
        var u = new User(name,phone);
        u.acceptTerms("mock-v1");
        return users.save(u);
    }
    static RegisterContacts request(String label, User to) {
        return new RegisterContacts("demo-add",List.of(
                new RegisterContacts.ContactRequest("one",label,to.getPhoneNumber())));
    }
}
