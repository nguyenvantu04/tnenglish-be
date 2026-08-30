package com.example.tnenglish.dto.request;


import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record LoginRequest(

        @Email(message = "Email phải đúng định dạng")
        @NotBlank(message = "Email không được để trống")
        @Size(max = 255)
        String email,

        @NotBlank(message = "Mật khẩu không được để trống")
        @Size(min = 8, max = 100,message = "Mật khẩu tối thiểu 8 ký tự")
        //@Pattern(regexp = ".*[A-Za-z].*", message = "password must contain a letter")
        //@Pattern(regexp = ".*\\d.*", message = "password must contain a digit")
        String password
) {

}
