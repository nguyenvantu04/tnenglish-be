package com.example.tnenglish.authservice.dto.request;

import java.util.List;

public record BatchUserRequest(List<String> ids) {
}
