package com.izak.auth_service.configuration;

import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaAuditing;

// Fills @CreatedDate / @LastModifiedDate in Auditable (created_at and updated_at are NOT NULL)
@Configuration
@EnableJpaAuditing
public class JpaConfig {
}
