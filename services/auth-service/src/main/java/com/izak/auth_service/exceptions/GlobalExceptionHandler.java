package com.izak.auth_service.exceptions;

import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.DisabledException;
import org.springframework.security.authentication.LockedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.util.Map;
import java.util.stream.Collectors;

/**
 * Turns common auth failures into clear HTTP statuses with a {"message": "..."} body,
 * which the frontend shows to the user. Without this, Spring Security reports most of
 * them as a bare 403.
 */
@Slf4j
@RestControllerAdvice
public class GlobalExceptionHandler {

  @ExceptionHandler(BadCredentialsException.class)
  public ResponseEntity<Map<String, String>> badCredentials(BadCredentialsException ex) {
    return error(HttpStatus.UNAUTHORIZED, "Invalid email or password");
  }

  @ExceptionHandler({DisabledException.class, LockedException.class})
  public ResponseEntity<Map<String, String>> accountUnavailable(RuntimeException ex) {
    return error(HttpStatus.FORBIDDEN, "This account is disabled or locked");
  }

  @ExceptionHandler(DataIntegrityViolationException.class)
  public ResponseEntity<Map<String, String>> conflict(DataIntegrityViolationException ex) {
    String detail = String.valueOf(ex.getMostSpecificCause().getMessage());
    if (detail.contains("email")) {
      return error(HttpStatus.CONFLICT, "An account with this email already exists");
    }
    log.warn("Data integrity violation: {}", detail);
    return error(HttpStatus.CONFLICT, "The request conflicts with existing data");
  }

  @ExceptionHandler(MethodArgumentNotValidException.class)
  public ResponseEntity<Map<String, String>> invalid(MethodArgumentNotValidException ex) {
    String message = ex.getBindingResult().getFieldErrors().stream()
          .map(e -> e.getField() + ": " + e.getDefaultMessage())
          .collect(Collectors.joining(", "));
    return error(HttpStatus.BAD_REQUEST, message);
  }

  private ResponseEntity<Map<String, String>> error(HttpStatus status, String message) {
    return ResponseEntity.status(status).body(Map.of("message", message));
  }
}
