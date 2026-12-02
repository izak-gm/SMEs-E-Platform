package com.izak.auth_service.configuration;

import com.izak.auth_service.user.entity.User;
import com.izak.auth_service.user.enums.Auth;
import com.izak.auth_service.user.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/**
 * Creates the first SUPER_ADMIN account on startup, because /register/admin is only open
 * to a signed-in SUPER_ADMIN. Runs only when BOOTSTRAP_ADMIN_EMAIL and
 * BOOTSTRAP_ADMIN_PASSWORD are set and no SUPER_ADMIN exists yet, so restarts and later
 * password changes are never overwritten.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class AdminBootstrap implements ApplicationRunner {

  private final UserRepository userRepository;
  private final PasswordEncoder passwordEncoder;

  @Value("${BOOTSTRAP_ADMIN_EMAIL:}")
  private String email;

  @Value("${BOOTSTRAP_ADMIN_PASSWORD:}")
  private String password;

  @Override
  public void run(ApplicationArguments args) {
    if (email.isBlank() || password.isBlank()) {
      log.info("Admin bootstrap skipped: BOOTSTRAP_ADMIN_EMAIL/BOOTSTRAP_ADMIN_PASSWORD not set");
      return;
    }
    if (userRepository.existsByAuth(Auth.SUPER_ADMIN)) {
      log.info("Admin bootstrap skipped: a SUPER_ADMIN already exists");
      return;
    }
    if (userRepository.findByEmail(email).isPresent()) {
      log.warn("Admin bootstrap skipped: {} is already registered with another role", email);
      return;
    }

    userRepository.save(User.builder()
          .email(email)
          .auth(Auth.SUPER_ADMIN)
          .password(passwordEncoder.encode(password))
          .build());
    log.info("Admin bootstrap: created SUPER_ADMIN {}", email);
  }
}
