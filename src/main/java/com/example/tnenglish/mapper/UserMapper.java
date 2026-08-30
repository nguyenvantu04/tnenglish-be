package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.RegisterRequest;
import com.example.tnenglish.dto.request.UserUpdateRequest;
import com.example.tnenglish.dto.response.AdminUserResponse;
import com.example.tnenglish.dto.response.RegisterResponse;
import com.example.tnenglish.dto.response.UserResponse;
import com.example.tnenglish.entity.User;
import org.mapstruct.BeanMapping;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.mapstruct.MappingTarget;
import org.mapstruct.NullValuePropertyMappingStrategy;

import java.time.Instant;

@Mapper(componentModel = "spring")
public interface UserMapper {
    RegisterResponse toRegisterResponse(User user);

    User toUser(RegisterRequest request);

    @Mapping(target = "premiumActive", expression = "java(isPremiumActive(user))")
    UserResponse toUserResponse(User user);

    @Mapping(target = "premiumActive", expression = "java(isPremiumActive(user))")
    AdminUserResponse toAdminUserResponse(User user);

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    void updateUser(UserUpdateRequest request, @MappingTarget User user);

    default Boolean isPremiumActive(User user) {
        return user != null && user.hasActivePremium(Instant.now());
    }
}
