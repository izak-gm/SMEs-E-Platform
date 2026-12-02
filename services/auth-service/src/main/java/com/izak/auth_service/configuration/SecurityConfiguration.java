package com.izak.auth_service.configuration;

import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfigurationSource;

@Configuration
@EnableWebSecurity
@RequiredArgsConstructor
public class SecurityConfiguration {
  // Public sign-up is only for buyers and sellers. Admin accounts are created by a
  // signed-in SUPER_ADMIN (see SUPER_ADMIN_ONLY_URL); the first SUPER_ADMIN comes from
  // AdminBootstrap at startup.
  private static final String[] WHITE_LIST_URL = {
      "/v1/api/auth/register",
      "/v1/api/auth/register/seller",
      "/v1/api/auth/login",
      "/error", // lets real errors (e.g. 409/500) reach the client instead of becoming 403
      "/swagger-ui/**",
      "/v3/api-docs/**"
  };

  private static final String[] SUPER_ADMIN_ONLY_URL = {
      "/v1/api/auth/register/admin"
  };

  private static final String[] WHITE_LIST_USER_URL = {
      "/v1/api/auth/me/**"
  };

  private static final String[] WHITE_LIST_SELLER_URL = {
      "/v1/api/auth/me/**",
      "/v1/api/auth/buyers/**"
  };

  private static final String[] WHITE_LIST_ADMIN_URL = {
      "/v1/api/auth/me/**",
      "/v1/api/auth/users/**",
      "/v1/api/auth/buyers/**",
      "/v1/api/auth/sellers/**"
  };

  private final JwtAuthenticationFilter jwtAuthenticationFilter;
  private final InternalServiceAuthFilter internalServiceAuthFilter;
  private final CorsConfigurationSource corsConfigurationSource; //  Injected bean

  @Bean
  public SecurityFilterChain securityFilterChain(HttpSecurity httpSecurity) throws Exception {
    return httpSecurity
        .cors(cors -> cors.configurationSource(corsConfigurationSource)) //  use external config
        .csrf(AbstractHttpConfigurer::disable)
        .authorizeHttpRequests(auth -> auth
            .requestMatchers(SUPER_ADMIN_ONLY_URL).hasRole("SUPER_ADMIN")
            .requestMatchers(WHITE_LIST_URL).permitAll()
            .requestMatchers(WHITE_LIST_SELLER_URL).hasRole("SELLER")
            .requestMatchers(WHITE_LIST_USER_URL).hasRole("USER")
            .requestMatchers(WHITE_LIST_ADMIN_URL).hasAnyRole("ADMIN", "SERVICE")
            .anyRequest().fullyAuthenticated()
        )
        .sessionManagement(session -> session
            .sessionCreationPolicy(SessionCreationPolicy.STATELESS)
        )
        .addFilterBefore(internalServiceAuthFilter, UsernamePasswordAuthenticationFilter.class)
        .addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class)
        .build();
  }
}
